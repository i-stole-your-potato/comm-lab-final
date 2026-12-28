from pathlib import Path
import sys
import numpy as np
import pandas as pd
from scipy.io import loadmat
import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt
from matplotlib.colors import ListedColormap
from matplotlib.lines import Line2D
from PIL import Image
root=Path(__file__).resolve().parent
src=(Path(sys.argv[1]) if len(sys.argv)>1 else root.parent)/'results'/'ota_20261208'
d=loadmat(root/'measured.mat',squeeze_me=True)
g=pd.read_csv(src/'gain_sweep.csv')
caps=pd.read_csv(src/'timing/captures.csv')
c=caps[caps.Mode.isin(['untimed','timed'])].sort_values(['Pair','Mode'],ascending=[True,False]).reset_index(drop=True)
assert list(c.Mode)==['untimed','timed']*8
assert np.array_equal(d['errors'],c[['QuadI','QuadQ','JointI','JointQ']].values)
assert np.array_equal(d['phase'].sum(axis=1)*2,c.Bits)
print(c.Frames.sum(),c.Bits.sum(),d['ser'].reshape(8,2,2).sum(0))
e=d['errors'].reshape(8,2,2,2).astype(float)
bits=c.Bits.values.reshape(8,2)
ber=100*e.sum((0,3))/bits.sum(0)[:,None]
axis=200*e.sum(0)/bits.sum(0)[:,None,None]
ser=200*d['ser'].reshape(8,2,2).sum(0)/bits.sum(0)[:,None]
for row in pd.read_csv(src/'timing/detectors.csv').itertuples():
 assert abs(ber[int(row.Mode=='timed'),int(row.Detector=='joint')]-100*row.BER)<1e-9
ink='#15314a';teal='#007e79';red='#bc4d29';cold='#315aa1';pal=[cold,teal,red,'#86419d']
plt.rcParams.update({'font.family':'DejaVu Sans','text.color':ink,'axes.labelcolor':ink,'axes.spines.top':False,'axes.spines.right':False,'axes.edgecolor':'#a4b3c2','axes.grid':True,'grid.alpha':.17,'axes.axisbelow':True,'axes.titleweight':'bold','axes.titlepad':10,'font.size':11,'xtick.color':ink,'ytick.color':ink})
names=[]
def begin(title,n=2):
 global fig
 fig,ax=plt.subplots(1,n,figsize=(12,5.6),squeeze=False)
 fig.subplots_adjust(left=.085,right=.965,bottom=.20,top=.765,wspace=.30)
 fig.text(.055,.895,title,size=18,weight='bold')
 return ax[0]
def save(name,note):
 fig.text(.055,.045,note,size=10,color='#405b70')
 fig.savefig(root/(name+'.png'),dpi=155)
 names.append(name)
 plt.close(fig)
def planes(a):
 a.axvline(0,color='#6a7884',lw=.8);a.axhline(0,color='#6a7884',lw=.8)
 a.set(xlabel='In-phase',ylabel='Quadrature',xlim=(-2.65,2.65),ylim=(-1.7,1.7),aspect='equal')
z=d['samples'];lab=d['labels'].astype(int)
ax=begin('Which transmitted bits form each cluster?')
for m,a in enumerate(ax):
 planes(a)
 idx=np.random.default_rng(25).permutation(len(z))
 v=z[idx,m]
 a.scatter(v.real,v.imag,s=5,c=np.array(pal)[lab[idx,m]],alpha=.55,edgecolors='none')
 a.set_title(['Untimed start','Common hardware start'][m])
fig.legend(handles=[Line2D([],[],marker="o",color=c,ls="",label=format(j,"02b")) for j,c in enumerate(pal)],loc='upper right',bbox_to_anchor=(.965,.965),ncol=4,frameon=False,markerscale=1)
save('01_constellations','Pair 1  |  First 32 locked frames per capture. Colors show the transmitted I and Q bits at each intended symbol time.')
cent=d['centers']
ax=begin('How the receiver decides which bits were sent')
x,y=np.meshgrid(np.linspace(-2.65,2.65,501),np.linspace(-1.7,1.7,321))
for j,a in enumerate(ax):
 v=z[:256,1];p=lab[:256,1]
 def detect(u):
  if j==0:return 2*(u.real>0)+(u.imag>0).astype(int)
  return np.argmin(abs(u[...,None]-cent),axis=-1)
 a.imshow(detect(x+1j*y),origin='lower',extent=(-2.65,2.65,-1.7,1.7),cmap=ListedColormap(pal),alpha=.16,interpolation='nearest')
 a.scatter(v.real,v.imag,c=np.array(pal)[p],s=10)
 bad=v[detect(v)!=p]
 a.scatter(bad.real,bad.imag,facecolors='none',edgecolors='black',s=38,lw=.9)
 if j: a.scatter(cent.real,cent.imag,c='black',marker='+',s=105)
 a.set(xlabel='In-phase',ylabel='Quadrature',aspect='equal')
 a.set_title(['Quadrant','Pilot-based joint'][j]+'  |  '+str(len(bad))+' symbol errors')
save('02_decision','Pair 1  |  First timed frame, 256 symbols. Shading shows decision regions. Rings mark errors. Crosses mark pilot estimates.')
a,b=begin('What changed when both transmitters started together?')
for m,labm in enumerate(['Untimed','Timed']):
 u=c.iloc[m::2];a.plot(u.Pair,u.Lag_samples,'o-',color=[red,teal][m],label=labm)
a.set(xlabel='Capture pair',ylabel='TX2 delay (samples)',ylim=(-6,65),xticks=range(1,9),title='Median delay from pilots')
a.legend(frameon=False)
def rates(a,values,title,labels):
 for i,col in enumerate([red,teal]):
  loc=np.arange(2)+(i-.5)*.30
  a.scatter(values[:,i],loc,s=65,color=col,label=labels[i])
  for x0,y0 in zip(values[:,i],loc):a.annotate(f'{x0:.4f}%',(x0,y0),xytext=(7,0),textcoords='offset points',va='center',size=10)
 a.set(xscale='log',xlim=(.0009,1600),ylim=(1.45,-.48),yticks=[0,1],yticklabels=['Untimed','Timed'],title=title,xlabel='Error rate (%)  ·  log scale')
 a.legend(loc='upper center',ncol=2,frameon=False,fontsize=9)
rates(b,ber,'Locked-frame BER',['Quadrant','Joint'])
save('03_timing_ber','Eight paired captures  |  Sample period: 2.5 microseconds. Each BER uses total errors divided by total locked bits.')
ax=begin('Which bit accounts for the errors?')
for i,a in enumerate(ax):rates(a,axis[:,i,:],['Quadrant detector','Joint detector'][i],['I bit','Q bit'])
save('04_bit_errors','Eight pairs  |  Each axis carries one bit per symbol. Its error rate uses half the total locked bit count.')
a,b=begin('How often did the receiver lock and decode correctly?')
for m in range(2):
 u=c.iloc[m::2];y0=100*u.Frames/u.CompleteSlots
 a.plot(u.Pair,y0,'o-' if not m else 's--',color=[red,teal][m],label=['Untimed','Timed'][m]+f'  {100*u.Frames.sum()/u.CompleteSlots.sum():.2f}%')
a.set(title='Frame lock by capture',xlabel='Capture pair',ylabel='Locked frames / complete slots (%)',ylim=(95.6,97.15),xticks=range(1,9));a.legend(frameon=False,fontsize=9)
rates(b,ser,'Symbol error rate after lock',['Quadrant','Joint'])
save('05_lock_ser','Frame lock counts complete slots, including frames split across reads. Symbol error rates only include locked frames.')
a,=begin('How far did the received phase move from the intended QPSK angle?',1)
for m in range(2):
 h=d['phase'][m::2].sum(0)
 a.stairs(100*h/h.sum(),d['edges'],label=['Untimed','Timed'][m],color=[red,teal][m],lw=2)
a.set(xlabel='Signed phase difference (degrees)',ylabel='Locked symbols per 5° bin (%)',xticks=range(-180,181,45),xlim=(-180,180));a.legend(frameon=False)
save('06_phase','Eight pairs  |  The received samples include noise, timing effects and channel distortion. No noise-free phase is available.')
a,b=begin('How did BER vary with transmit gain in the earlier trials?')
for (mu,sub),col in zip(g.groupby('Mu'),[cold,teal]):
 a.plot(sub.TxGain_dB,sub.BER*100,'o-',label=f'μ = {mu:g}',color=col)
a.set(title='BER by TX gain',xlabel='TX gain (dB)',ylabel='Locked-frame BER (%)',ylim=(21,30),xticks=sorted(g.TxGain_dB.unique()));a.legend(frameon=False)
mat=g.pivot(index='Mu',columns='TxGain_dB',values='BER')*100
b.grid(False);b.imshow(mat,cmap='Blues',vmin=21,vmax=30,aspect='auto')
b.set(title='BER (%) by power ratio and TX gain',xlabel='TX gain (dB)',ylabel='Power ratio μ',xticks=range(5),xticklabels=mat.columns,yticks=[0,1],yticklabels=['1','4'])
for (i,j),v in np.ndenumerate(mat.values):b.text(j,i,f'{v:.2f}',ha='center',va='center',color='white' if v>26 else ink)
save('07_gain','Historical untimed captures  |  One run per cell. TX gain is a device setting, not a measured SNR. Timing offsets varied.')
a,b=begin('How was received power distributed at the USRP-2920?')
for m in range(2):
 p=d['power'][:,m];r=p/p.mean();col=[red,teal][m];name=['Untimed','Timed'][m]
 a.plot(np.sort(r)[::128],np.arange(0,len(p),128)/len(p),color=col,label=name,lw=2)
 sub=c.iloc[m::2];b.plot(sub.Pair,sub.ReceivedPower*1e5,'o-',color=col,label=name)
a.set(title='Empirical CDF, pair 1',xlabel='Sample power / capture mean',ylabel='Cumulative fraction',xlim=(0,4));a.legend(frameon=False)
b.set(title='Mean digital power by capture',xlabel='Capture pair',ylabel='Mean |IQ|²  (× 10⁻⁵)',xticks=range(1,9));b.legend(frameon=False)
save('08_power','Raw receiver IQ includes pilots and guards. These measurements describe the intended receiver, not an independent observer.')
thumb=Image.new('RGB',(960,900),'white')
for i,n in enumerate(names):
 with Image.open(root/(n+'.png')) as im:thumb.paste(im.resize((480,224)),(480*(i%2),225*(i//2)))
thumb.save(root/'overview.png')
print('BER',ber,'axis',axis,'SER',ser)
