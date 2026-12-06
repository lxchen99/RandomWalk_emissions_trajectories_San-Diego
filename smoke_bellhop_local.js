const fs = require('fs');
const path = require('path');
const {spawnSync} = require('child_process');

const root = __dirname;
const binary = process.env.SD_SIM_BELLHOP;
if (!binary) throw new Error('Set SD_SIM_BELLHOP to the native Bellhop3D executable.');
const output = path.join(root, 'local_smoke_results');
fs.mkdirSync(output, {recursive: true});
const lines = fs.readFileSync(path.join(root,'assets','SD_3D_50x40.env'),'utf8').split(/\r?\n/);
const headerEnd = lines.findIndex(line => line.includes("'A~'")) + 1;
const receiver = [2.6,2.3,0.005];
const rows = [];
for (let d=1; d<=2; d++) {
    for (let e=1; e<=3; e++) {
        const source = d===1 ? [2.5+(e-1)*0.00042,2.2,0.003] : [2.7+(e-1)*0.00105,2.1,0.007];
        const work = path.join(output,`d${d}_emission${e}`);
        fs.mkdirSync(work,{recursive:true});
        for (const ext of ['ssp','bty']) fs.copyFileSync(path.join(root,'assets',`SD_3D_50x40.${ext}`),path.join(work,`event.${ext}`));
        const dx=receiver[0]-source[0],dy=receiver[1]-source[1];
        const bearing=(Math.atan2(dy,dx)*180/Math.PI+360)%360;
        const text=["'SD event'",...lines.slice(1,headerEnd+1),'1',`${source[0].toFixed(6)} /`,'1',`${source[1].toFixed(6)} /`,'1',`${(source[2]*1000).toFixed(2)} /`,'1',`${(receiver[2]*1000).toFixed(2)} /`,'1',`${Math.hypot(dx,dy).toFixed(6)} /`,'1',`${bearing.toFixed(6)} /`,"'AG   3'",'10 1','-15 15 /','5 1','0 360 /','0.0 40 40 9500.0',"'MS' 0.3 100.0","1 5 'P'",''].join('\n');
        fs.writeFileSync(path.join(work,'event.env'),text);
        const start=Date.now();
        const run=spawnSync(binary,['event'],{cwd:work,encoding:'utf8',timeout:60000});
        fs.writeFileSync(path.join(work,'bellhop.log'),(run.stdout||'')+(run.stderr||''));
        if(run.error || run.status!==0) throw new Error(`Bellhop failed in ${work}: ${run.error || run.status}`);
        const tokens=fs.readFileSync(path.join(work,'event.arr'),'utf8').trim().split(/\s+/);
        let i=0;
        if(tokens[i++]!=="'3D'") throw new Error('Expected 3D arrivals');
        const frequency=Number(tokens[i++]);
        for(let field=0;field<6;field++) {
            const count=Number(tokens[i++]);
            if(count!==1) throw new Error('Expected a single source/receiver coordinate');
            i+=count;
        }
        i++;
        const count=Number(tokens[i++]);
        const delays=[];
        for(let k=0;k<count;k++) {
            const data=tokens.slice(i,i+10).map(Number);
            if(data.length!==10 || data.some(x=>!Number.isFinite(x))) throw new Error('Invalid arrival record');
            delays.push(data[2]);
            i+=10;
        }
        if(count<2) throw new Error(`Insufficient arrivals for DRTD in ${work}`);
        rows.push({dolphin:d,emission:e,source_km:source,receiver_km:receiver,frequency_hz:frequency,arrivals:count,min_delay_s:Math.min(...delays),max_delay_s:Math.max(...delays),elapsed_sec:(Date.now()-start)/1000});
        console.log(`dolphin ${d}, emission ${e}: ${count} arrivals`);
    }
}
const result={test:'native Bellhop only; deterministic source fixtures; MATLAB pipeline not executed',passed:true,calls:rows.length,rows};
fs.writeFileSync(path.join(output,'bellhop_summary.json'),JSON.stringify(result,null,2)+'\n');
console.log(`Passed ${rows.length} native Bellhop calls. Results: ${output}`);
