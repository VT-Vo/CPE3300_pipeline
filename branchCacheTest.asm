.data
ARRAY: .word 50

.text

# success case
# xA = A for all x1 to x11
addi x1,zero,1
addi x2,zero,2
addi x3,zero,3
addi x4,zero,4
addi x5,zero,5
nop
add x6,x4,x2 #x6 = 6
and x7,x1,x3 #x7 = 1
or x8,x5,zero #x8 = 5
sll x9,x4,x2 #x9 = 16
add x7,x7,x6 #x7 = 7
slt x10,x9,x8 #x10 = 0
add x8,x5,x3 #x8 = 8
sub x9,x9,x7 #x9 = 9
add x10,x7,x3 #x10 = 10
sra x11,x8,x1 #x11 = 4
xor x11,x8,x3 #x11 = 11

nop
nop
nop
nop
nop

# RAW TESTS

# success case:
# xA = A - 10 for all x11 - x19
# x20 = 3
# x21 = 0
addi x11, zero, 1    # x11 = 1
addi x12, x11, 1     # x12 = 2   rs1 dist 1
xor  x13, x11, x12   # x13 = 3   rs1 dist 2, rs2 dist 1
sll  x16, x13, x11   # x16 = 6   rs1 dist 1
add  x19, x16, x13   # x19 = 9   rs1 dist 1, rs2 dist 2
slli x14, x11, 2     # x14 = 4
addi x15, x14, 1     # x15 = 5   dist 1
slli x18, x14, 1     # x18 = 8   dist 2
xor  x17, x14, x13   # x17 = 7   dist 3
addi x20, zero, 1    # x20 = 1
addi x20, x20, 1     # x20 = 2
addi x20, x20, 1     # x20 = 3   both stages hold x20: must take the newest
addi x0,  zero, 5    # x0 stays 0
add  x21, x0, x0     # x21 = 0   must NOT forward the 5

nop
nop
nop
nop
nop

# LW TESTS

# success case:
# x1 = 0x400
# x2 = 23
# x3 = 9
# x4 = 7
# x5 = 14
# x6 = 9
# x7 = 2
# x8 = 16
# x9 = 5
# x10 = 0
addi x1, zero, 1024   # x1 = 0x400 
addi x2, zero, 7      # x2 = 7
sw   x2, 0(x1)        # M[0x400] = 7
addi x3, zero, 9      # x3 = 9
sw   x3, 4(x1)        # M[0x404] = 9
addi x3, zero, 5      # x3 = 5
sw   x3, 12(x1)       # M[0x40C] = 5
sw   x1, 8(x1)        # M[0x408] = 0x400 (pointer)

lw   x4, 0(x1)        # x4 = 7
add  x5, x4, x4       # x5 = 14
lw   x6, 4(x1)        # x6 = 9
sub  x7, x6, x4       # x7 = 2
lw   x8, 0(x1)        # x8 = 7
addi x10, zero, 1     # x10 = 1
add  x8, x8, x6       # x8 = 16
lw   x9, 8(x1)        # x9 = 0x400
lw   x9, 12(x9)       # x9 = 5
lw   x0, 0(x1)        # x0 stays 0
add  x10, x0, x0      # x10 = 0
lw   x3, 4(x1)        # x3 = 9
sw   x3, 16(x1)       # M[0x410] = 9
lw   x2, 16(x1)       # x2 = 9 
add  x2, x2, x5       # x2 = 23 

nop
nop
nop
nop
nop
nop
nop
nop
nop

# BRANCH PREDICT TEST

# intended register values
# x0-x10: corresponding value
# x11: a (10 taken branches)
# x12: 8 (8 correctly non-taken branches)
# x17: FFFFFFFF (-1)
# x18: 5
# x19: F
# x20: 1

addi x0,  x0, 0 
addi x1,  x0, 1
addi x2,  x0, 2
addi x3,  x0, 3
addi x4,  x0, 4
addi x5,  x0, 5
addi x6,  x0, 6
addi x7,  x0, 7
addi x8,  x0, 8
addi x9,  x0, 9
addi x10, x0, 10
addi x17, x0, -1 
li x11, 0
li x12, 0
li x13, 0
li x14, 0
li x15, 0
li x16, 0
li x18, 0
li x19, 0
li x20, 0

# x13, x14 = 1, FAIL
beq  x1, x1, tk1 
addi x13, x0, 1
addi x14, x0, 1
tk1:
addi x11, x11, 1 

# x15 = 2, FAIL
beq  x1, x2, fail2
addi x12, x12, 1

# x13, x14 = 3, FAIL
bne  x3, x4, tk3 
addi x13, x0, 3
addi x14, x0, 3
tk3:
addi x11, x11, 1

# x15 = 4, FAIL
bne  x5, x5, fail4 
addi x12, x12, 1 

# x13, x14 = 5, FAIL
blt  x6, x7, tk5
addi x13, x0, 5
addi x14, x0, 5
tk5:
addi x11, x11, 1

# x15 = 6, FAIL
blt  x7, x6, fail6
addi x12, x12, 1

# x13, x14 = 7, FAIL
bge  x8, x8, tk7
addi x13, x0, 7
addi x14, x0, 7
tk7:
addi x11, x11, 1

# x15 = 8, FAIL
bge  x8, x9, fail8
addi x12, x12, 1

# x13, x14 = 9, FAIL
bltu x9, x10, tk9
addi x13, x0, 9
addi x14, x0, 9
tk9:
addi x11, x11, 1

# x15 = 10, FAIL
bgeu x9, x10, fail10
addi x12, x12, 1

# x13, x14 = 11, FAIL
blt  x17, x1, tk11
addi x13, x0, 11
addi x14, x0, 11
tk11:
addi x11, x11, 1

# x15 = 12, FAIL
bltu x17, x1, fail12
addi x12, x12, 1

#x13, x14 = 13, FAIL
bgeu x17, x10, tk13
addi x13, x0, 13
addi x14, x0, 13
tk13:
addi x11, x11, 1

# x15 = 14, FAIL
bge  x17, x0, fail14
addi x12, x12, 1

# x13 = 15, FAIL
beq  x0, x0, tk15
beq  x0, x0, b15
addi x14, x0, 15
tk15:
addi x11, x11, 1

# x15 = 16, FAIL
bne  x1, x1, fail16     
beq  x2, x2, tk16    
addi x13, x0, 16
addi x14, x0, 16
tk16:
addi x11, x11, 1     
addi x12, x12, 1    

# x13 = 17, FAIL
beq  x3, x3, tk17
addi x13, x0, 17
tk17:
addi x11, x11, 1

# x18 != 5, x19 != 15, x20 != 1, FAIL
loop:
addi x18, x18, 1     # i++
add  x19, x19, x18   # sum += i
nop                  
blt  x18, x5, loop 
addi x20, x20, 1     

# CACHE TEST 1 - HITS
# 7-instruction loop, run 4 times
# pass 1 misses on every instr, passes 2-4 are all hits
# success: x21 = 4 (passes), x22 = 10 (1+2+3+4), x26 = 7
addi x25, x0, 4          # number of passes for both tests
addi x21, x0, 0
addi x22, x0, 0
hitloop:
addi x21, x21, 1         # pass number
add  x22, x22, x21       # sum of pass numbers
addi x26, x21, 0         # filler so the loop has some length
addi x26, x26, 1
addi x26, x26, 1
addi x26, x26, 1
blt  x21, x25, hitloop

# CACHE TEST 2 - CONFLICT MISSES
# blockA and blockB start 64 bytes apart
# same cache rows w different tags, they evict each other
# Every pass misses on every instr
# success: x23 = 4 (passes), x24 = 16 (4 per pass)
addi x23, x0, 0
addi x24, x0, 0
j    blockA
.balign 64
blockA:
addi x23, x23, 1         # pass number
addi x24, x24, 1
addi x24, x24, 1
j    blockB              # 64 bytes later: same rows, different tag
.balign 64
blockB:
addi x24, x24, 1
addi x24, x24, 1
blt  x23, x25, blockA
j    cachedone
cachedone:

done:
beq  x0, x0, done
addi x16, x0, 99

# fails
fail2:  addi x15, x0, 2
     beq  x0, x0, done
fail4:  addi x15, x0, 4
     beq  x0, x0, done
fail6:  addi x15, x0, 6
     beq  x0, x0, done
fail8:  addi x15, x0, 8
     beq  x0, x0, done
fail10: addi x15, x0, 10
     beq  x0, x0, done
fail12: addi x15, x0, 12
     beq  x0, x0, done
fail14: addi x15, x0, 14
     beq  x0, x0, done
fail16: addi x15, x0, 16
     beq  x0, x0, done
b15: addi x13, x0, 15
     beq  x0, x0, done