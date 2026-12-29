import subprocess, os, glob
CH=glob.glob(os.path.expanduser("~/Library/Caches/ms-playwright/chromium_headless_shell-*/chrome-headless-shell-mac-arm64/chrome-headless-shell"))[0]
def shot(svg,out,w,h,scale=1,bg="00000000"):
    p=os.path.abspath(out)+".html"; open(p,"w").write(f'<!doctype html><meta charset="utf-8"><style>html,body{{margin:0;padding:0;overflow:hidden}}svg{{display:block}}</style>{svg}')
    r=subprocess.run([CH,"--disable-gpu","--hide-scrollbars",f"--default-background-color={bg}",f"--force-device-scale-factor={scale}",f"--window-size={w},{h}",f"--screenshot={os.path.abspath(out)}","file://"+p],capture_output=True,text=True,timeout=60)
    os.remove(p); assert os.path.exists(out),r.stderr[-400:]
