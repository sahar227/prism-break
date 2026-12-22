import sys,glob
from PIL import Image
src,out,cols,w=sys.argv[1],sys.argv[2],int(sys.argv[3]),int(sys.argv[4]); idx=[int(x) for x in sys.argv[5].split(',')] if len(sys.argv)>5 else None
f=sorted(glob.glob(src+'/*.jpg')); f=[f[i] for i in idx if i<len(f)] if idx else f
ims=[Image.open(x) for x in f]; h=w*9//16; r=-(-len(ims)//cols); s=Image.new('RGB',(cols*w,r*h))
for i,m in enumerate(ims): s.paste(m.resize((w,h),Image.LANCZOS),((i%cols)*w,(i//cols)*h))
s.save(out); print(len(glob.glob(src+'/*.jpg')),s.size)
