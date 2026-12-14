// launchwatch <seconds> <out.csv> [require-arg-substring]
// Waits for a NEW non-simulator process whose executable is .../iPhone.app/iPhone (the iOS app on the
// Mac), then every 20 ms writes: wall ms since the process started, the main thread's CPU ms, every
// thread's CPU ms together, resident MB. Reads through libproc only (no task port, no attach), so the
// app runs undisturbed and an App Store build can be watched the same way as a development one.
#include <libproc.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <sys/time.h>
#include <sys/sysctl.h>
static double now_ms(void){ struct timeval tv; gettimeofday(&tv,NULL); return tv.tv_sec*1000.0+tv.tv_usec/1000.0; }
static int has_arg(pid_t pid, const char *needle){
    if(!needle) return 1;
    int mib[3]={CTL_KERN,KERN_PROCARGS2,pid}; static char buf[1<<18]; size_t len=sizeof buf;
    if(sysctl(mib,3,buf,&len,NULL,0)!=0) return 0;
    size_t n=strlen(needle);
    for(size_t i=0;i+n<=len;i++) if(memcmp(buf+i,needle,n)==0) return 1;
    return 0;
}
static int is_target(pid_t pid){
    char path[PROC_PIDPATHINFO_MAXSIZE];
    if(proc_pidpath(pid,path,sizeof path)<=0) return 0;
    size_t l=strlen(path); const char *suffix="/iPhone.app/iPhone"; size_t s=strlen(suffix);
    if(l<s||strcmp(path+l-s,suffix)!=0) return 0;
    if(strstr(path,"CoreSimulator")) return 0;
    return 1;
}
int main(int argc,char**argv){
    if(argc<3){fprintf(stderr,"usage\n");return 2;}
    double seconds=atof(argv[1]); const char*needle=argc>3?argv[3]:NULL;
    static pid_t pids[8192]; static pid_t seen[8192]; int nseen=0;
    int n=proc_listpids(PROC_ALL_PIDS,0,pids,sizeof pids)/sizeof(pid_t);
    for(int i=0;i<n;i++) if(pids[i]>0&&is_target(pids[i])) seen[nseen++]=pids[i];
    pid_t pid=0; double waitStart=now_ms();
    while(!pid){
        n=proc_listpids(PROC_ALL_PIDS,0,pids,sizeof pids)/sizeof(pid_t);
        for(int i=0;i<n&&!pid;i++){
            if(pids[i]<=0||!is_target(pids[i])) continue;
            int old=0; for(int k=0;k<nseen;k++) if(seen[k]==pids[i]) old=1;
            if(old) continue;
            if(!has_arg(pids[i],needle)) continue;
            pid=pids[i];
        }
        if(!pid){ if(now_ms()-waitStart>2400000){fprintf(stderr,"no process\n");return 1;} usleep(10000); }
    }
    struct proc_bsdinfo bi; proc_pidinfo(pid,PROC_PIDTBSDINFO,0,&bi,sizeof bi);
    double start=bi.pbi_start_tvsec*1000.0+bi.pbi_start_tvusec/1000.0;
    char path[PROC_PIDPATHINFO_MAXSIZE]; proc_pidpath(pid,path,sizeof path);
    FILE*f=fopen(argv[2],"w");
    fprintf(f,"# pid %d start_epoch_ms %.0f detected_after_ms %.0f path %s\n",pid,start,now_ms()-start,path);
    fprintf(f,"wall_ms,main_cpu_ms,all_cpu_ms,rss_mb,threads\n");
    printf("pid %d detected %.0f ms after its start\n",pid,now_ms()-start); fflush(stdout);
    static uint64_t tids[4096];
    while(now_ms()-start<seconds*1000.0){
        int bytes=proc_pidinfo(pid,PROC_PIDLISTTHREADS,0,tids,sizeof tids);
        if(bytes<=0) break;
        int tn=bytes/sizeof(uint64_t); double mainms=0,all=0;
        for(int i=0;i<tn;i++){
            struct proc_threadinfo ti;
            if(proc_pidinfo(pid,PROC_PIDTHREADINFO,tids[i],&ti,sizeof ti)<=0) continue;
            double ms=(ti.pth_user_time+ti.pth_system_time)/1e6;
            if(i==0) mainms=ms;
            all+=ms;
        }
        struct proc_taskinfo pti; double rss=0;
        if(proc_pidinfo(pid,PROC_PIDTASKINFO,0,&pti,sizeof pti)>0) rss=pti.pti_resident_size/1048576.0;
        fprintf(f,"%.0f,%.1f,%.1f,%.0f,%d\n",now_ms()-start,mainms,all,rss,tn);
        usleep(20000);
    }
    fclose(f); printf("done %d\n",pid); return 0;
}
