function b210_timing_trials(executable,batch,txSerial,rxIP,rxSerial)
% Fixed gain and power ratio, independently restarted radios per capture.
% Reuse a seed within each pair, alternate order, and refuse to mix batches.
if isfolder(batch),error('Choose a new output directory for the trial.');end
mkdir(batch);
for k=1:8
    group=fullfile(batch,sprintf('pair%02d',k));
    order=[false,true];
    if mod(k,2)==0,order=fliplr(order);end
    for timed=order
        mode="untimed";if timed,mode="timed";end
        uhd_bench_capture(executable,fullfile(group,mode),txSerial,rxIP,rxSerial, ...
            1,20,"ota-fixed",81030+k,timed);
    end
    if ismember(k,[1,4,8])
        for fixture=["ota-muted","ota-tx1-only","ota-tx2-only","ota-muted"]
            uhd_bench_capture(executable,fullfile(group,"controls"),txSerial,rxIP,rxSerial, ...
                1,20,fixture,81030+k);
        end
    end
end
end
