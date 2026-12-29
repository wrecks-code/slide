#!/usr/bin/env python3
"""How far apart the colours of each set stay with the kinds of colour blindness (Machado 2009, full strength, distance in Lab).
S has to match COLOR_SETS in Theme.lua, the rest its COLORS. The second part is why the blue of the sign is only for windows."""
import itertools
M={'deutan':[[.367322,.860646,-.227968],[.280085,.672501,.047413],[-.011820,.042940,.968881]],
'protan':[[.152286,1.052583,-.204868],[.114503,.786281,.099216],[-.003882,-.048116,1.051998]],
'tritan':[[1.255528,-.076749,-.178779],[-.078411,.930809,.147602],[.004733,.691367,.303900]],'normal':[[1,0,0],[0,1,0],[0,0,1]]}
lin=lambda c:c/12.92 if c<=.04045 else ((c+.055)/1.055)**2.4
def lab(r):
    X=.4124*r[0]+.3576*r[1]+.1805*r[2];Y=.2126*r[0]+.7152*r[1]+.0722*r[2];Z=.0193*r[0]+.1192*r[1]+.9505*r[2]
    f=lambda t:t**(1/3) if t>.008856 else 7.787*t+16/116
    x,y,z=f(X/.9505),f(Y),f(Z/1.089);return 116*y-16,500*(x-y),200*(y-z)
S={'standard':dict(target=(.925,.933,.949),low=(1,.812,.2),cast=(1,.627,.302),fixed=(.9,.13,.2),attack=(1,.29,.29)),
'redgreen':dict(target=(1,1,1),low=(1,.86,.1),cast=(.25,.62,1),fixed=(.85,.25,.05),attack=(1,.29,.29)),
'blueyellow':dict(target=(1,1,1),low=(1,.32,.32),cast=(.1,.78,.72),fixed=(.72,.1,.5),attack=(.8,.25,1)),
'strong':dict(target=(1,1,1),low=(1,.95,0),cast=(1,.45,0),fixed=(.72,.1,1),attack=(1,.29,.29))}
for n,s in S.items():
  for v in M:
    L={k:lab([min(1,max(0,sum(m*lin(c) for m,c in zip(row,col)))) for row in M[v]]) for k,col in s.items()}
    d={a+'-'+b:round(sum((x-y)**2 for x,y in zip(L[a],L[b]))**.5) for a,b in itertools.combinations(L,2)}
    print(n,v,min(d.values()),d)
# Your side beside everything else in a fight: the blue it has, and the two of the sign.
OTHERS=dict(them=(1,.627,.302),gold=(1,.812,.2),hostile=(.86,.2,.18),calm=(.45,.47,.51),purple=(.72,.1,.5))
OURS=dict(us=(.435,.694,1),blue=(.184,.42,1),lightblue=(.498,.651,1))
seen=lambda c,v:lab([min(1,max(0,sum(m*lin(x) for m,x in zip(row,c)))) for row in M[v]])
apart={n:min((round(sum((x-y)**2 for x,y in zip(seen(c,v),seen(o,v)))**.5),k,v) for k,o in OTHERS.items() for v in M) for n,c in OURS.items()}
for n,(d,k,v) in apart.items(): print('fight',n,'nearest',d,'to',k,v)
assert apart['us'][0]>max(apart['blue'][0],apart['lightblue'][0]),'the blue of the sign may be used in fights too'
bright=lambda c:.2126*lin(c[0])+.7152*lin(c[1])+.0722*lin(c[2])
contrast=lambda a,b:(max(bright(a),bright(b))+.05)/(min(bright(a),bright(b))+.05)
WHITE,PANEL=(.925,.933,.949),(.055,.06,.074)
print('white on blue %.1f, light blue on a panel %.1f, blue on a panel %.1f'%(contrast(WHITE,OURS['blue']),contrast(OURS['lightblue'],PANEL),contrast(OURS['blue'],PANEL)))
