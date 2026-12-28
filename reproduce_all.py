"""Reproduce the 12 simulation and 8 measurement figures without transmitting."""
import argparse
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile
import os
from PIL import Image
import pandas as pd

def main():
    a=argparse.ArgumentParser(description=__doc__)
    a.add_argument('--mode',choices=['plots','replay','full'],default='replay')
    a.add_argument('--root',type=Path,default=Path(__file__).resolve().parent)
    a.add_argument('--out',type=Path,help='new output folder (defaults to a unique directory)')
    args=a.parse_args()
    src=args.root.resolve()
    if args.mode!='plots' and not shutil.which('matlab'):
        raise SystemExit('MATLAB is required for replay/full. Try --mode plots.')
    if args.out:
        out=args.out.resolve()
        out.mkdir(parents=True,exist_ok=False)
    else:
        out=Path(tempfile.mkdtemp(prefix='GCC_replay_',dir=src))
    print('Output:',out,flush=True)
    def copy(name):
        f=out/name
        f.parent.mkdir(parents=True,exist_ok=True)
        shutil.copy2(src/name,f)
    def run(*cmd):
        print('Running',*cmd,flush=True)
        subprocess.run(cmd,cwd=out,check=True,env=dict(os.environ,PYTHONUTF8='1'))
    def py(*cmd):run(sys.executable,*cmd)
    def quote(p):return "'"+str(p).replace("'","''")+"'"
    figs=out/'figures'
    (figs/'marp').mkdir(parents=True)
    m=Path('usrp/measured_figures')
    data=Path('usrp/results/ota_20261208')
    for name in ['make_figures.py','tools/plot_ber_theory.py','tools/verify_results.py',
                 'usrp/summarize_ota.py','usrp/summarize_timing.py','usrp/b210_decode.m',
                 'usrp/b210_fixture.m','usrp/b210_verify_payload.m',m/'export_measured_iq.m',m/'make_measured.py']:
        copy(name)
    for name in ['gcc_sim','gcc_config','gcc_summary','run_project','run_theory_lab','check_model']:
        copy(name+'.m')
    if args.mode!='full':
        for f in (src/'results').glob('*'):
            if f.suffix in ['.csv','.mat']:copy(f.relative_to(src))
    if args.mode=='plots':
        for name in ['gain_sweep.csv','timing/captures.csv','timing/detectors.csv']:copy(data/name)
        copy(m/'measured.mat')
    else:
        cap=src/'usrp/captures'
        if not (cap/'timing_repair/validation/pair08').exists():
            archive=src.parent/'USRP_IQ_Captures.zip'
            if not archive.exists():raise SystemExit('Missing captures and USRP_IQ_Captures.zip. Try --mode plots.')
            cap=out/'usrp/captures'
            with zipfile.ZipFile(archive) as z:
                for file in z.namelist():
                    if file.startswith('GCC_Final/usrp/captures/') and not file.endswith('/'):
                        rel=Path(file).relative_to('GCC_Final/usrp/captures')
                        target=(cap/rel).resolve()
                        if cap not in target.parents:raise ValueError(file)
                        target.parent.mkdir(exist_ok=True,parents=True)
                        with z.open(file) as f,target.open('wb') as g:shutil.copyfileobj(f,g)
        batch=cap/'timing_repair/validation'
        run('matlab','-batch',"addpath('usrp','usrp/measured_figures'); b210_verify_payload("+quote(batch)+"); export_measured_iq("+quote(cap)+");")
        py('usrp/summarize_ota.py',cap/'ota_20261208',data)
        py('usrp/summarize_timing.py','--batch',batch,'--archive',cap,'--out',data/'timing')
    py(m/'make_measured.py')
    if args.mode=='full':
        run('matlab','-batch','check_model; run_project')
    py('make_figures.py')
    py('tools/plot_ber_theory.py')
    py('tools/verify_results.py')
    for folder,count in [(figs,12),(out/m,8)]:
        files=sorted(folder.glob('[0-9][0-9]_*.png'))
        if [int(f.name[:2]) for f in files]!=list(range(1,count+1)):raise RuntimeError(files)
        for f in files:
            with Image.open(f) as img:img.verify()
    det=pd.read_csv(out/data/'timing/detectors.csv')
    print(det[['Mode','Detector','Frames','Bits','BER']].to_string(index=False))
    print('Verified 12 simulation figures + 8 USRP figures. Output:',out)
if __name__=='__main__':main()
