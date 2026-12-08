# Directed branch / jump test. Results are checked against the ISS, so every
# value ends up in a register or in memory at 0x4000.
    .text
    .globl _start
_start:
    li   s0, 0x4000          # result pointer
    li   t0, 5
    li   t1, -3
    li   t2, 5

    # --- each branch type, taken and not taken (with forwarding into branch)
    addi a0, zero, 0
    beq  t0, t2, 1f          # taken
    addi a0, a0, 1           # wrong path (must not execute)
1:  bne  t0, t2, 2f          # not taken
    addi a0, a0, 2
2:  blt  t1, t0, 3f          # signed taken (-3 < 5)
    addi a0, a0, 4
3:  bltu t1, t0, 4f          # unsigned NOT taken (0xfffffffd > 5)
    addi a0, a0, 8
4:  bge  t0, t1, 5f          # taken
    addi a0, a0, 16
5:  bgeu t0, t1, 6f          # not taken
    addi a0, a0, 32
6:  sw   a0, 0(s0)

    # --- ALU result forwarded straight into a branch
    addi t3, zero, 7
    addi t3, t3, -7
    beq  t3, zero, 7f
    addi a1, zero, 99        # wrong path
7:  sw   a1, 4(s0)

    # --- load immediately followed by dependent branch (lw stall + branch)
    sw   t0, 8(s0)
    lw   t4, 8(s0)
    bne  t4, t0, bad
    lw   t5, 8(s0)
    beq  t5, t0, 8f
    j    bad
8:
    # --- wrong-path store and wrong-path branch must be squashed
    li   t6, 0x1234
    beq  zero, zero, 9f
    sw   t6, 12(s0)          # wrong path store
    beq  zero, zero, bad     # wrong path branch
9:
    # --- back-to-back branches
    bne  zero, zero, bad
    beq  zero, zero, 10f
    j    bad
10: bne  t0, t2, bad
    blt  t0, t1, bad

    # --- loop: trains the predictor, exits once (mispredict at the end)
    li   a2, 0
    li   a3, 20
11: addi a2, a2, 3
    addi a3, a3, -1
    bne  a3, zero, 11b
    sw   a2, 16(s0)

    # --- nested loops with alternating inner branch
    li   s1, 0
    li   s2, 6
12: li   s3, 5
13: andi s4, s3, 1
    beq  s4, zero, 14f
    addi s1, s1, 1
    j    15f
14: addi s1, s1, 100
15: addi s3, s3, -1
    bgt  s3, zero, 13b
    addi s2, s2, -1
    bnez s2, 12b
    sw   s1, 20(s0)

    # --- jal link value used immediately (EX/MEM forward of PC+4)
    jal  ra, f1
    sw   a4, 24(s0)
    # --- jalr through a register just written (forward into jalr)
    la   t0, f2
    jalr ra, 0(t0)
    sw   a5, 28(s0)
    # --- same jalr returns to different places (target changes)
    li   s5, 0
    jal  ra, inc
    jal  ra, inc
    jal  ra, inc
    call inc
    sw   s5, 32(s0)
    # --- jalr with odd target (bit 0 must be cleared)
    la   t0, f3
    addi t0, t0, 1
    jalr ra, 0(t0)
    sw   a6, 36(s0)
    # --- jump over code with jal x0
    j    16f
    li   a7, 0xbad
16: sw   a7, 40(s0)
    # --- lw then jalr using the loaded value
    la   t0, f4
    sw   t0, 44(s0)
    lw   t1, 44(s0)
    jalr ra, 0(t1)
    sw   a0, 48(s0)
    # --- auipc/lui still fine
    auipc t2, 0
    lui   t3, 0xabcde
    sw    t2, 52(s0)
    sw    t3, 56(s0)
    li   gp, 1
    j    done

f1: addi a4, ra, 0           # ra is in EX/MEM right now
    jr   ra
f2: addi a5, ra, 1
    ret
inc:
    addi s5, s5, 1
    ret
f3: addi a6, zero, 77
    ret
f4: addi a0, zero, 55
    ret
bad:
    li   gp, 0xdead
done:
    sw   gp, 60(s0)
    j    .
