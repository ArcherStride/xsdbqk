import argparse, os, sys, io, time, json
import numpy as np
import pandas as pd

parser=argparse.ArgumentParser(description='Reconstruct the S17 strict bilateral GDELT extraction, duplicate profile and monthly indices.')
parser.add_argument('--raw',required=True,help='Raw bilateral GDELT CSV from the complete archive.')
parser.add_argument('--released',required=True,help='Current data/monthly/gdelt_scores.csv used only for the correlation check.')
parser.add_argument('--out',required=True,help='Output directory for newly reconstructed files.')
args=parser.parse_args()
RAW=os.path.abspath(args.raw)
OUT=os.path.abspath(args.out)
RELEASED=os.path.abspath(args.released)
os.makedirs(OUT,exist_ok=True)
sys.stdout=io.TextIOWrapper(sys.stdout.buffer,encoding='utf-8',errors='replace')

TARGET={
    'JPN':'Japan','USA':'United States','KOR':'South Korea','DEU':'Germany',
    'MYS':'Malaysia','SGP':'Singapore','RUS':'Russia','GBR':'United Kingdom',
    'NLD':'Netherlands','AUS':'Australia','ITA':'Italy','THA':'Thailand',
    'FRA':'France','IDN':'Indonesia','CAN':'Canada','PHL':'Philippines',
    'SAU':'Saudi Arabia','IND':'India','BEL':'Belgium','BRA':'Brazil',
    'MEX':'Mexico','ARE':'United Arab Emirates','IRN':'Iran','ESP':'Spain','VNM':'Vietnam',
}
CODES=sorted(TARGET.keys())
CODE2IDX={c:i for i,c in enumerate(CODES)}
NAME_OF=[TARGET[c] for c in CODES]
USECOLS=['GlobalEventID','EventDate','Actor1Code','Actor2Code','EventCode','GoldsteinScale','NumArticles','NumMentions','Direction']
CHUNK=1_500_000
SHIFT=11.0

t0=time.time()
print('[1/4] hash keys + monthly volume + daily log-sum')
mon,keyh,partner,direc,logsc,nart=[],[],[],[],[],[]
date_int=[]
nrows=0
chunk_dates=[]
for ch in pd.read_csv(RAW,encoding='utf-8-sig',usecols=USECOLS,chunksize=CHUNK,low_memory=False):
    n=len(ch);nrows+=n
    ch['EventDate']=pd.to_datetime(ch['EventDate'],errors='coerce')
    ch=ch.dropna(subset=['EventDate','GoldsteinScale'])
    d=ch['EventDate']
    ym=(d.dt.year*100+d.dt.month).astype('int32')
    di=d.dt.strftime('%Y%m%d').astype('int32')
    a1=ch['Actor1Code'].astype(str).str.upper().str.extract(r'^([A-Z]{3})',expand=False)
    a2=ch['Actor2Code'].astype(str).str.upper().str.extract(r'^([A-Z]{3})',expand=False)
    diri=ch['Direction'].astype(str).str.strip()
    pcode=np.where(diri=='CHN->Partner',a2,np.where(diri=='Partner->CHN',a1,None))
    ok=np.array([p in CODE2IDX for p in pcode]) if len(pcode) else np.zeros(0,bool)
    if ok.sum()==0:continue
    sel=ok
    pidx=np.array([CODE2IDX[p] for p in pcode[sel]],dtype='int8')
    dcode=np.where(diri.values[sel]=='CHN->Partner',1,0).astype('int8')
    gs=pd.to_numeric(ch['GoldsteinScale'],errors='coerce').values[sel]
    logs=np.log(np.clip(gs,-10.0,10.0)+SHIFT)
    na=pd.to_numeric(ch['NumArticles'],errors='coerce').fillna(1).values[sel]
    k1=a1.values[sel];k2=a2.values[sel];ec=ch['EventCode'].astype(str).values[sel]
    keydf=pd.DataFrame({'d':di.values[sel],'a1':k1,'a2':k2,'ec':ec})
    kh=pd.util.hash_pandas_object(keydf,index=False).values.astype('uint64')
    mon.append(ym.values[sel]);keyh.append(kh);partner.append(pidx)
    direc.append(dcode);logsc.append(logs.astype('float32'))
    nart.append(na.astype('float32'));date_int.append(di.values[sel])
    chunk_dates.append((str(d.min().date()),str(d.max().date()),int(ch['EventDate'].isna().sum())))
    print('chunk rows=%d kept=%d cum=%d %.0fs'%(n,sel.sum(),sum(len(x) for x in mon),time.time()-t0),flush=True)

MON=np.concatenate(mon);KEY=np.concatenate(keyh);PIDX=np.concatenate(partner)
DIR=np.concatenate(direc);LOGS=np.concatenate(logsc);NART=np.concatenate(nart);DI=np.concatenate(date_int)
N=len(MON)
print('total kept rows:',N,'elapsed %.0fs'%(time.time()-t0),flush=True)
print('[2/4] exact global dedup by key hash',flush=True)
order=np.argsort(KEY,kind='mergesort');ks=KEY[order]
uniq_first_loc=np.ones(N,dtype=bool);uniq_first_loc[1:]=ks[1:]!=ks[:-1]
n_unique=int(uniq_first_loc.sum());dup_rows=N-n_unique
keep=np.zeros(N,dtype=bool);keep[order[uniq_first_loc]]=True
print('unique keys:',n_unique,'duplicate rows:',dup_rows,'dup share: %.4f'%(dup_rows/N),flush=True)
dfp=pd.DataFrame({'ym':MON,'pidx':PIDX,'key':KEY,'keep':keep})
prof=dfp.groupby('ym').agg(n=('key','size'),n_uniq=('keep','sum')).reset_index();prof['P']='ALL';prof['dup_share']=1-prof['n_uniq']/prof['n']
prof_all=prof.copy()
prof_p=dfp.groupby(['pidx','ym']).agg(n=('key','size'),n_uniq=('keep','sum')).reset_index()
prof_p['P']=[NAME_OF[i] for i in prof_p['pidx']];prof_p['dup_share']=1-prof_p['n_uniq']/prof_p['n']
prof_out=pd.concat([prof_all[['P','ym','n','n_uniq','dup_share']],prof_p[['P','ym','n','n_uniq','dup_share']]],ignore_index=True)
prof_out.to_csv(os.path.join(OUT,'13_gdelt_dup_profile.csv'),index=False,encoding='utf-8-sig')

print('[3/4] monthly index: raw vs dedup',flush=True)
def monthly_geo_index(pidx,direc,date_int,logs,mask=None):
    if mask is not None:pidx,direc,date_int,logs=pidx[mask],direc[mask],date_int[mask],logs[mask]
    d=pd.DataFrame({'p':pidx,'dir':direc,'date':date_int,'log':logs})
    day=d.groupby(['p','date'],observed=True)['log'].mean().reset_index()
    day['ym']=day['date']//100;day['score']=np.exp(day['log'])-SHIFT;day['logm']=np.log(day['score']+SHIFT)
    mo=day.groupby(['p','ym'],observed=True)['logm'].mean().reset_index();mo['idx']=np.exp(mo['logm'])-SHIFT
    mo['P']=[NAME_OF[i] for i in mo['p']]
    return mo[['P','ym','idx']].rename(columns={'idx':'index_geo'})

idx_raw=monthly_geo_index(PIDX,DIR,DI,LOGS)
idx_ded=monthly_geo_index(PIDX,DIR,DI,LOGS,keep)
print('index rows raw/dedup:',len(idx_raw),len(idx_ded),flush=True)
val=pd.read_csv(RELEASED,encoding='utf-8-sig')
val=val[val.Index_Type=='Aggregated'][['Partner','YearMonth','Index_Value']].copy()
val['ym']=pd.to_datetime(val['YearMonth']+'-01').dt.year*100+pd.to_datetime(val['YearMonth']+'-01').dt.month
m=idx_raw.merge(val,left_on=['P','ym'],right_on=['Partner','ym'],how='inner')
corr=np.corrcoef(m['index_geo'],m['Index_Value'])[0,1]
print('validation corr(raw geo index, released gdelt_scores)=',round(corr,4),'n=',len(m),flush=True)

print('[4/4] article-weighted index + volume',flush=True)
dall=pd.DataFrame({'p':PIDX,'ym':MON,'gs':LOGS,'na':NART,'keep':keep})
dall['gs_raw']=np.exp(dall['gs'])-SHIFT;dall['wsum']=dall['gs_raw']*dall['na']
agg=dall.groupby(['p','ym'],observed=True).agg(wsum=('wsum','sum'),w=('na','sum'),n=('gs_raw','size')).reset_index()
agg['index_artw']=agg['wsum']/agg['w'];agg['P']=[NAME_OF[i] for i in agg['p']]
ded=dall[dall['keep']].groupby(['p','ym'],observed=True).agg(n_ded=('gs_raw','size')).reset_index()
agg=agg.merge(ded,on=['p','ym'],how='left');agg['n_ded']=agg['n_ded'].fillna(0).astype(int);agg['dup_share']=1-agg['n_ded']/agg['n']
out_idx=agg[['P','ym','index_artw','n','n_ded','dup_share']].copy()
out_idx=out_idx.merge(idx_raw,on=['P','ym'],how='left').merge(idx_ded,on=['P','ym'],how='left')
out_idx.to_csv(os.path.join(OUT,'13_gdelt_monthly_index.csv'),index=False,encoding='utf-8-sig')
vol=dall.groupby('ym',observed=True).agg(n=('gs_raw','size'),n_ded=('keep','sum')).reset_index();vol['dup_share']=1-vol['n_ded']/vol['n']
vol.to_csv(os.path.join(OUT,'13_gdelt_monthly_volume.csv'),index=False,encoding='utf-8-sig')
pd.DataFrame({'item':['nrows_kept','n_unique_keys','dup_rows','dup_share','corr_raw_vs_released','chunk_date_ranges'],
              'value':[N,n_unique,dup_rows,round(dup_rows/N,4),round(corr,4),json.dumps(chunk_dates,ensure_ascii=False)]}).to_csv(os.path.join(OUT,'13_gdelt_dup_summary.csv'),index=False,encoding='utf-8-sig')
summary={'raw':RAW,'released':RELEASED,'output':OUT,'strict_rows':int(N),'unique_keys':n_unique,'duplicate_rows':int(dup_rows),'duplicate_share':float(dup_rows/N),'corr_raw_vs_released':float(corr),'seconds':round(time.time()-t0,2)}
with open(os.path.join(OUT,'s17_reconstruction_summary.json'),'w',encoding='utf-8') as f:json.dump(summary,f,ensure_ascii=False,indent=2)
print(json.dumps(summary,ensure_ascii=False),flush=True)
