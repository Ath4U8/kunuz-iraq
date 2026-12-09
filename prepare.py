import sys, os, json, shutil, re
mode = sys.argv[1] if len(sys.argv) > 1 else 'pre'

def pre():
    os.makedirs('lib', exist_ok=True); os.makedirs('assets', exist_ok=True)
    for f in ['main.dart', 'cloud.dart']:
        if os.path.exists(f): shutil.copy(f, 'lib/' + f)
    for f in ['knosh_idle.png', 'knosh_wave.png', 'knosh_face.png']:
        if os.path.exists(f): shutil.copy(f, 'assets/' + f)
    P = ["بغداد","بابل","كربلاء","النجف","القادسية","المثنى","ذي قار","ميسان","البصرة","واسط","ديالى","صلاح الدين","كركوك","نينوى","الأنبار","دهوك","أربيل","السليمانية","حلبجة"]
    out = []
    for p, name in enumerate(P):
        lv = []
        for i in range(1, 16):
            g = p*15+i-1; boss = i == 15
            k = 4 if g < 5 else 5 if g < 40 else 6
            moves = (20 if g < 5 else max(17, 25-g//15)) + (4 if boss else 0)
            n = 1 if i <= 5 else (2 if i < 15 else 3)
            diff = min(0.85, 0.5+g*0.0013+(0.05 if boss else 0))
            c = max(6, round(moves*5/(k*n)*diff))
            goals = {str((g+j) % k): c for j in range(n)}
            lv.append({"types": k, "moves": moves, "goals": goals, "boss": boss})
        out.append({"name": name, "levels": lv})
    json.dump(out, open('assets/levels.json', 'w'), ensure_ascii=False)

def post():
    from PIL import Image
    # app name + internet permission
    mf = 'android/app/src/main/AndroidManifest.xml'
    s = open(mf, encoding='utf-8').read()
    s = re.sub(r'android:label="[^"]*"', 'android:label="كنوز العراق"', s, count=1)
    if 'android.permission.INTERNET' not in s:
        s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET"/>\n    <application', 1)
    open(mf, 'w', encoding='utf-8').write(s)
    # launcher icons (corners filled with gold)
    ic = Image.open('icon.png').convert('RGBA')
    w, h = ic.size; side = min(w, h)
    ic = ic.crop(((w-side)//2, (h-side)//2, (w-side)//2+side, (h-side)//2+side))
    bg = Image.new('RGBA', ic.size, (246, 185, 59, 255)); bg.alpha_composite(ic); ic = bg
    for d, sz in {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}.items():
        dr = f'android/app/src/main/res/mipmap-{d}'
        os.makedirs(dr, exist_ok=True)
        ic.resize((sz, sz), Image.LANCZOS).convert('RGB').save(dr + '/ic_launcher.png')
    # remove adaptive icon so the png is used
    for d in ['mipmap-anydpi-v26']:
        p = f'android/app/src/main/res/{d}'
        if os.path.isdir(p): shutil.rmtree(p)

{'pre': pre, 'post': post}[mode]()
