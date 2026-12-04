# Builds the small brand fonts in assets/fonts: Latin plus the few CJK
# characters the designs use (add any new section mark to `cjk`).
#
#   python3 -m venv /tmp/fontenv && /tmp/fontenv/bin/pip install fonttools
#   # download into SRC from github.com/google/fonts (ofl/<family>/), named
#   # <family>_<file>, e.g. notosanssc_NotoSansSC[wght].ttf
#   /tmp/fontenv/bin/python tool/subset_fonts.py SRC assets/fonts
import sys, os
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.varLib import instancer
src, out = sys.argv[1], sys.argv[2]
cjk = '夢今日点検課題研修渔检查问题培训'
unicodes = list(range(0x20, 0x7F)) + list(range(0xA0, 0x180)) + list(range(0x2010, 0x2028)) \
    + list(range(0x2030, 0x203B)) + [0x20AC, 0x2122, 0x2190, 0x2192, 0x2212] + [ord(c) for c in cjk]
jobs = {
  'yume/ShipporiMincho-SemiBold.ttf': ('shipporimincho_ShipporiMincho-SemiBold.ttf', None),
  'yume/ZenKakuGothicNew-Regular.ttf': ('zenkakugothicnew_ZenKakuGothicNew-Regular.ttf', None),
  'yume/ZenKakuGothicNew-Medium.ttf': ('zenkakugothicnew_ZenKakuGothicNew-Medium.ttf', None),
  'yume/ZenKakuGothicNew-Bold.ttf': ('zenkakugothicnew_ZenKakuGothicNew-Bold.ttf', None),
  'bandar_nelayan/NotoSerifSC-Bold.ttf': ('notoserifsc_NotoSerifSC[wght].ttf', 700),
  'bandar_nelayan/NotoSansSC-Regular.ttf': ('notosanssc_NotoSansSC[wght].ttf', 400),
  'bandar_nelayan/NotoSansSC-Medium.ttf': ('notosanssc_NotoSansSC[wght].ttf', 500),
  'bandar_nelayan/NotoSansSC-Bold.ttf': ('notosanssc_NotoSansSC[wght].ttf', 700),
}
opts = subset.Options(); opts.layout_features = ['*']; opts.name_IDs = ['*']; opts.notdef_outline = True
for dst, (name, wght) in jobs.items():
    f = TTFont(os.path.join(src, name))
    s = subset.Subsetter(opts); s.populate(unicodes=unicodes); s.subset(f)
    if wght is not None:
        f = instancer.instantiateVariableFont(f, {'wght': wght}, updateFontNames=True)
    path = os.path.join(out, dst); os.makedirs(os.path.dirname(path), exist_ok=True)
    f.save(path)
    print(dst, os.path.getsize(path))
