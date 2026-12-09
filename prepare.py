import json, os, re, glob
from PIL import Image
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
        lv.append({"types":k,"moves":moves,"goals":{str((g+j)%k):c for j in range(n)},"boss":boss})
    out.append({"name":name,"levels":lv})
os.makedirs("assets",exist_ok=True)
json.dump(out,open("assets/levels.json","w"),ensure_ascii=False)
im=Image.open("icon.png").convert("RGBA"); W=im.width; s=W/1536
im.crop((int(540*s),int(60*s),int(1010*s),int(530*s))).save("assets/kunush.png")
m=int(W*0.07); sq=im.crop((m,m,W-m,W-m)).convert("RGB")
for d,sz in {"mdpi":48,"hdpi":72,"xhdpi":96,"xxhdpi":144,"xxxhdpi":192}.items():
    p="android/app/src/main/res/mipmap-"+d; os.makedirs(p,exist_ok=True)
    for f in glob.glob(p+"/ic_launcher.*"): os.remove(f)
    sq.resize((sz,sz),Image.LANCZOS).save(p+"/ic_launcher.png")
mf="android/app/src/main/AndroidManifest.xml"; t=open(mf,encoding="utf-8").read()
t=re.sub(r'android:label="[^"]*"','android:label="كنوز العراق"',t,count=1)
if "permission.INTERNET" not in t:
    t=t.replace("<application",'<uses-permission android:name="android.permission.INTERNET"/>\n    <application',1)
open(mf,"w",encoding="utf-8").write(t)
print("ok",len(out),"provinces")
