import random
import sys

args = sys.argv
if len(args) != 2 :
    print("incorrect number of arguments\nspecify length of password as the first argument")
    sys.exit()


chars = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ1234567890!@#$%^&*();`~|{}-+=[]"
password = ""
length = args[1] 

for i in range(0,int(length)-1):
    password = password + random.choice(chars)
print(password)
