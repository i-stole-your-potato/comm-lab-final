/* Windows UHD C transport for the 2901/2920 fixed calibration frames.
 * Working directory contains tx.f32 (one complex-float frame per channel,
 * channel-major). Each invocation creates a new, contiguous rx.f32 capture. */
#include <windows.h>
#include <stdio.h>
#include <math.h>
#include <string.h>
#include <uhd.h>

enum { reads = 16, block = 32768, repeats = 8 };
static uhd_tx_streamer_handle tx;
static uhd_tx_metadata_handle start, middle, end;
static float *wave[2];
static size_t chunk, sent_total;
static volatile LONG done;

static void check(uhd_error status, const char *op) {
    if (status != UHD_ERROR_NONE) {
        char error[1024] = {0};
        uhd_get_last_error(error, sizeof(error));
        fprintf(stderr, "%s: %s (%d)\n", op, error, (int)status);
        exit(EXIT_FAILURE);
    }
}
#define TRY(call) check((call), #call)

static DWORD WINAPI send_frames(void *unused) {
    (void)unused;
    while (!InterlockedCompareExchange(&done, 0, 0) && sent_total < 400000*5) {
        const void *buf[2] = {wave[0], wave[1]};
        size_t sent;
        TRY(uhd_tx_streamer_send(tx, buf, chunk, sent_total ? &middle : &start, 1, &sent));
        if (sent != chunk) { fprintf(stderr,"Short TX write\n"); return 1; }
        sent_total += sent;
    }
    const void *buf[2] = {wave[0],wave[1]};
    size_t sent;
    TRY(uhd_tx_streamer_send(tx, buf, 0, &end, 1, &sent));
    return 0;
}

int main(int argc, char **argv) {
    if (argc != 5 && !(argc==6 && strcmp(argv[5],"--untimed-control")==0)) {
        fprintf(stderr,"Usage: uhd_capture TX_serial RX_IP gain_dB carrier_Hz [--untimed-control]\n");
        return 2;
    }
    double gain = atof(argv[3]), freq = atof(argv[4]);
    if (!isfinite(gain) || gain < 0 || gain > 54 || freq != 915e6) return 2;
    char txaddr[160], rxaddr[160];
    snprintf(txaddr,sizeof(txaddr),"type=b200,serial=%s,master_clock_rate=20000000",argv[1]);
    snprintf(rxaddr,sizeof(rxaddr),"type=usrp2,addr=%s",argv[2]);
    FILE *input=fopen("tx.f32","rb");
    if (!input || fseek(input,0,SEEK_END)) return 2;
    long bytes=ftell(input);
    if (bytes<=0 || bytes%16 || bytes>1600000) return 2;
    size_t frame=(size_t)bytes/16;
    rewind(input);
    chunk=frame*repeats;
    for (int ch=0;ch<2;ch++) {
        wave[ch]=calloc(2*chunk,sizeof(float));
        if (!wave[ch] || fread(wave[ch],2*sizeof(float),frame,input)!=frame) return 2;
        for (int k=1;k<repeats;k++) memcpy(wave[ch]+2*k*frame,wave[ch],frame*2*sizeof(float));
    }
    fclose(input);
    uhd_usrp_handle rxdev, txdev;
    TRY(uhd_usrp_make(&rxdev,rxaddr));
    TRY(uhd_usrp_make(&txdev,txaddr));
    size_t channels[2]={0,1};
    uhd_stream_args_t rxargs={"fc32","sc16","",channels,1}, txargs={"fc32","sc16","",channels,2};
    uhd_tune_request_t tune={freq,UHD_TUNE_REQUEST_POLICY_AUTO,0,UHD_TUNE_REQUEST_POLICY_AUTO,0,""};
    uhd_tune_result_t tuned;
    TRY(uhd_usrp_set_rx_antenna(rxdev,"RX2",0));
    TRY(uhd_usrp_set_rx_freq(rxdev,&tune,0,&tuned));
    TRY(uhd_usrp_set_rx_gain(rxdev,25,0,""));
    TRY(uhd_usrp_set_rx_rate(rxdev,400000,0));
    double rate;
    TRY(uhd_usrp_get_rx_rate(rxdev,0,&rate));
    if (fabs(rate-400000)>1) return 3;
    for (int ch=0;ch<2;ch++) {
        TRY(uhd_usrp_set_tx_rate(txdev,400000,ch));
        TRY(uhd_usrp_get_tx_rate(txdev,ch,&rate));
        if (fabs(rate-400000)>1) return 3;
        TRY(uhd_usrp_set_tx_antenna(txdev,"TX/RX",ch));
        TRY(uhd_usrp_set_tx_gain(txdev,gain,ch,""));
        TRY(uhd_usrp_set_tx_freq(txdev,&tune,ch,&tuned));
    }
    uhd_rx_streamer_handle rx;
    uhd_rx_metadata_handle md;
    TRY(uhd_rx_metadata_make(&md));
    TRY(uhd_rx_streamer_make(&rx));
    TRY(uhd_usrp_get_rx_stream(rxdev,&rxargs,rx));
    TRY(uhd_tx_streamer_make(&tx));
    TRY(uhd_usrp_get_tx_stream(txdev,&txargs,tx));
    TRY(uhd_tx_metadata_make(&middle,false,0,0,false,false));
    TRY(uhd_tx_metadata_make(&end,false,0,0,false,true));
    FILE *output=fopen("rx.f32","wb");
    float *samples=malloc(block*2*sizeof(float));
    if (!output || !samples) return 2;
    Sleep(350);
    /* Give both TX DSPs the same device-time start, regardless of when
     * their first USB packets arrive. RX acquisition uses its own preamble. */
    int64_t sec;
    double frac;
    if (argc==5) {
        TRY(uhd_usrp_get_time_now(txdev,0,&sec,&frac));
        frac += 0.1;
        if (frac >= 1.0) { ++sec; frac -= 1.0; }
        TRY(uhd_tx_metadata_make(&start,true,sec,frac,true,false));
        printf("TX timed start=%lld+%.9f\n",(long long)sec,frac);
    } else {
        TRY(uhd_tx_metadata_make(&start,false,0,0,true,false));
        puts("TX untimed control");
    }
    HANDLE worker=CreateThread(NULL,0,send_frames,NULL,0,NULL);
    if (!worker) return 2;
    Sleep(180);
    uhd_stream_cmd_t cmd={UHD_STREAM_MODE_NUM_SAMPS_AND_DONE,block*reads,true,0,0};
    TRY(uhd_rx_streamer_issue_stream_cmd(rx,&cmd));
    size_t total=0, target=block*reads;
    while (total<target) {
        size_t n=0, want=target-total<block ? target-total : block;
        void *buf[1]={samples};
        TRY(uhd_rx_streamer_recv(rx,buf,want,&md,2,false,&n));
        uhd_rx_metadata_error_code_t err;
        TRY(uhd_rx_metadata_error_code(md,&err));
        if (err || !n || fwrite(samples,2*sizeof(float),n,output)!=n) {
            fprintf(stderr,"RX discontinuity or write failure: %d\n",(int)err); break;
        }
        total+=n;
    }
    fclose(output);
    InterlockedExchange(&done,1);
    WaitForSingleObject(worker,INFINITE);
    DWORD txstatus;
    GetExitCodeThread(worker,&txstatus);
    CloseHandle(worker);
    uhd_async_metadata_handle event;
    TRY(uhd_async_metadata_make(&event));
    unsigned faults=0;
    bool valid;
    do {
        TRY(uhd_tx_streamer_recv_async_msg(tx,&event,0.15,&valid));
        if (valid) {
            uhd_async_metadata_event_code_t code;
            TRY(uhd_async_metadata_event_code(event,&code));
            if (code!=UHD_ASYNC_METADATA_EVENT_CODE_BURST_ACK) {
                fprintf(stderr,"TX async event: %d\n",(int)code); faults++;
            }
        }
    } while (valid);
    printf("RX received=%zu TX sent_per_channel=%zu TX async_faults=%u\n",total,sent_total,faults);
    TRY(uhd_tx_streamer_free(&tx)); TRY(uhd_rx_streamer_free(&rx));
    TRY(uhd_usrp_free(&txdev)); TRY(uhd_usrp_free(&rxdev));
    return total==target && !txstatus && !faults ? 0 : 1;
}
