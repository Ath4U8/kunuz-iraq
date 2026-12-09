import json
P=["بغداد","بابل","كربلاء","النجف","القادسية","المثنى","ذي قار","ميسان","البصرة","واسط","ديالى","صلاح الدين","كركوك","نينوى","الأنبار","دهوك","أربيل","السليمانية","حلبجة"]
out=[]
for p,name in enumerate(P):
    lv=[]
    for i in range(1,16):
        g=p*15+i-1; boss=i==15
        k=4 if g<5 else 5 if g<40 else 6
        moves=(20 if g<5 else max(17,25-g//15))+(4 if boss else 0)
        n=1 if i<=5 else (2 if i<15 else 3)
        diff=min(0.85,0.5+g*0.0013+(0.05 if boss else 0))
        c=max(6,round(moves*5/(k*n)*diff))
        goals={str((g+j)%k):c for j in range(n)}
        lv.append({"types":k,"moves":moves,"goals":goals,"boss":boss})
    out.append({"name":name,"levels":lv})
json.dump(out,open("assets/levels.json","w"),ensure_ascii=False,indent=1)
print(len(out),"provinces",sum(len(x["levels"]) for x in out),"levels")
