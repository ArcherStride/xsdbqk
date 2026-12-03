cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
D0<-fread(file.path(GH,"data/analysis/paired_panel_annual.csv"));D0<-D0[opinion_analysis==1]
B<-999;set.seed(20261118)
run_wcb<-function(d,xs,target,label){
 y<-"favorable_z_170";dd<-d[complete.cases(d[,c(y,xs),with=FALSE])]
 dd[,country:=factor(country)];setorder(dd,country,year)
 f_full<-as.formula(sprintf("%s~%s|country+year",y,paste(xs,collapse="+")))
 fu<-feols(f_full,data=dd,cluster=~country,notes=FALSE);ct<-coeftable(fu)
 bhat<-ct[target,"Estimate"];se_fix<-ct[target,"Std. Error"];tobs<-bhat/se_fix
 other<-setdiff(xs,target);rhs<-if(length(other))paste(other,collapse="+")else "1"
 fr<-feols(as.formula(sprintf("%s~%s|country+year",y,rhs)),data=dd,cluster=~country,notes=FALSE)
 mu0<-fitted(fr);u0<-dd[[y]]-mu0;gvec<-as.integer(dd$country);G<-length(unique(dd$country));tstar<-numeric(B)
 for(b in seq_len(B)){
  w<-sample(c(-1,1),G,replace=TRUE);dd[,ystar:=mu0+u0*w[gvec]]
  fb<-feols(as.formula(sprintf("ystar~%s|country+year",paste(xs,collapse="+"))),data=dd,cluster=~country,notes=FALSE)
  cb<-coeftable(fb);tstar[b]<-cb[target,"Estimate"]/cb[target,"Std. Error"]
 }
 p<-(1+sum(abs(tstar)>=abs(tobs)))/(B+1);q<-as.numeric(quantile(abs(tstar),.95));mcse<-sqrt(p*(1-p)/B)
 cat(label,"b=",bhat,"p_asym=",ct[target,"Pr(>|t|)"],"p_wcb=",p,"G=",G,"\n")
 list(summary=data.table(model=label,target=target,bhat=bhat,se_country=se_fix,p_asymptotic=ct[target,"Pr(>|t|)"],t_obs=tobs,p_wcb=p,mcse=mcse,ci_lo=bhat-q*se_fix,ci_hi=bhat+q*se_fix,q95_abs_t=q,n=nrow(dd),n_clusters=G,B=B,seed=20261118,method="Restricted outcome-resampling wild cluster bootstrap; Rademacher; country clusters; linear FE"),draws=data.table(model=label,draw=seq_len(B),tstar=tstar))
}
res<-list();draws<-list()
for(db in c("gdelt","icews","phoenix","tsinghua")){
 x<-paste0(db,"_mean");r<-run_wcb(D0,x,x,paste0("single_",db));res[[length(res)+1]]<-r$summary;draws[[length(draws)+1]]<-r$draws
}
xs<-c("gdelt_mean","icews_mean","phoenix_mean")
for(x in xs){r<-run_wcb(D0,xs,x,paste0("horse3_",x));res[[length(res)+1]]<-r$summary;draws[[length(draws)+1]]<-r$draws}
xs4<-c(xs,"tsinghua_mean")
for(x in xs4){r<-run_wcb(D0,xs4,x,paste0("horse4_",x));res[[length(res)+1]]<-r$summary;draws[[length(draws)+1]]<-r$draws}
S<-rbindlist(res);W<-rbindlist(draws);fwrite(S,file.path(OUT,"opinion_wcb_summary.csv"));fwrite(W,file.path(OUT,"opinion_wcb_draws.csv"));print(S)
