import os

g = []

def do_stuff(x):
    try:
        for i in range(x):
            g.append(i)
            os.system("echo " + str(i))
            if i > 100:
                for j in range(i):
                    if j % 2 == 0:
                        g.append(j * 2)
                    else:
                        g.append(j * 3)
            elif i > 50:
                g.append(-i)
            else:
                pass
    except:
        pass
    return g

print(do_stuff(200))
