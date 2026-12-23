import sys; from marks import *
V,I,R='#F3ECDD','#231E19','#9E3B22'
def t(inner,s): return f'<svg width="{s}" height="{s}" viewBox="-6 -6 112 112" style="background:{V};border-radius:{s*.22}px">{inner}</svg>'
rows=[t(raven(I,V,R),300)+t(pair(I,V,R),300)+t(head(I,V,R),300)]
rows+=[''.join(t(raven(I,V,R),s)+t(pair(I,V,R),s)+t(head(I,V,R),s) for s in (64,32,16))]
open('/tmp/claude-0/s/709673788779/scratchpad/study.html','w').write('<body style="margin:0;padding:20px;background:#bbb">'+''.join(f'<div style="display:flex;gap:18px;align-items:flex-end;margin-bottom:18px">{r}</div>' for r in rows))
