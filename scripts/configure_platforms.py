from pathlib import Path
import plistlib
root=Path(__file__).resolve().parents[1]
p=root/'android/app/src/main/AndroidManifest.xml'
if p.exists():
    s=p.read_text()
    permissions=['INTERNET','CAMERA','ACCESS_COARSE_LOCATION','ACCESS_FINE_LOCATION']
    for item in permissions:
        if f'android.permission.{item}' not in s:
            s=s.replace('<application',f'<uses-permission android:name="android.permission.{item}" />\n    <application',1)
    s=s.replace('android:label="lapor_pak"','android:label="Lapor Pak"')
    # Supabase uses the configured confirmation page; no token or service key embedded.
    p.write_text(s)
p=root/'ios/Runner/Info.plist'
if p.exists():
    with p.open('rb') as f: d=plistlib.load(f)
    d.update(CFBundleDisplayName='Lapor Pak', NSCameraUsageDescription='Ambil foto kondisi kerusakan fasilitas umum.', NSPhotoLibraryUsageDescription='Pilih foto bukti laporan atau foto profil.', NSLocationWhenInUseUsageDescription='Temukan lokasi kerusakan di peta.')
    with p.open('wb') as f: plistlib.dump(d,f,sort_keys=False)
# Use the web brand mark for launcher icons (pre-rendered in common native sizes).
import shutil, re
icons=root/'scripts/icons'
for density,size in {'mdpi':48,'hdpi':72,'xhdpi':96,'xxhdpi':144,'xxxhdpi':192}.items():
    dest=root/f'android/app/src/main/res/mipmap-{density}/ic_launcher.png'
    if dest.parent.exists(): shutil.copyfile(icons/f'{size}.png',dest)
for dest in (root/'ios/Runner/Assets.xcassets/AppIcon.appiconset').glob('Icon-App-*.png'):
    m=re.fullmatch(r'Icon-App-([\d.]+)x[\d.]+@(\d)x.png',dest.name)
    if m:
        source=icons/f'{round(float(m[1])*int(m[2]))}.png'
        if source.exists(): shutil.copyfile(source,dest)
