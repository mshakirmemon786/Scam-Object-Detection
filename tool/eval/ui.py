"""Tiny adb UI helper: python -I ui.py tap "Text or content-desc regex" | shot out.png | dump"""
import subprocess, sys, re, os, xml.etree.ElementTree as ET
ADB = os.path.join(os.environ['LOCALAPPDATA'], 'Android', 'Sdk', 'platform-tools', 'adb.exe')
env = dict(os.environ, MSYS_NO_PATHCONV='1')
def adb(*a, out=False):
    r = subprocess.run([ADB, *a], capture_output=True, env=env)
    return r.stdout if out else r.stdout.decode(errors='ignore')
def dump():
    adb('shell', 'uiautomator', 'dump', '/sdcard/ui.xml')
    return ET.fromstring(adb('exec-out', 'cat', '/sdcard/ui.xml', out=True).decode('utf-8', 'ignore'))
def find(pattern):
    for n in dump().iter('node'):
        t = (n.get('text') or '') + '|' + (n.get('content-desc') or '')
        if re.search(pattern, t, re.I):
            b = list(map(int, re.findall(r'\d+', n.get('bounds'))))
            return (b[0] + b[2]) // 2, (b[1] + b[3]) // 2, t
def tap(pattern):
    r = find(pattern)
    if not r: print('NOT FOUND', pattern); return False
    adb('shell', 'input', 'tap', str(r[0]), str(r[1])); print('tapped', r[2][:60]); return True
if __name__ == '__main__':
    c = sys.argv[1]
    if c == 'tap': sys.exit(0 if tap(sys.argv[2]) else 1)
    if c == 'shot':
        open(sys.argv[2], 'wb').write(adb('exec-out', 'screencap', '-p', out=True))
    if c == 'dump':
        for n in dump().iter('node'):
            t = (n.get('text') or '') + '|' + (n.get('content-desc') or '')
            if t != '|': print(n.get('bounds'), t[:80])
