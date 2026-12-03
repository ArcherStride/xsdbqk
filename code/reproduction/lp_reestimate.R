cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
OUT <- file.path(REPO, "outputs", "reproduction", "lp")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
panel <- fread(file.path(GH,"data/analysis/panel_clean.csv"));setnames(panel,sub("^\ufeff","",names(panel)))
panel[,month:=as.Date(month)][,YearMonth:=month]
read_score_long <- function(csv,db_name){
 dt <- fread(csv);setnames(dt,sub("^\ufeff","",names(dt)));dt[,YearMonth:=as.Date(paste0(YearMonth,"-01"))]
 dt <- dcast(dt,Partner+YearMonth~Index_Type,value.var="Index_Value")
 setnames(dt,c("Aggregated","CHN->Partner","Partner->CHN"),c("Pol_Agg","Pol_CHN_Partner","Pol_Partner_CHN"),skip_absent=TRUE)
 dt[,db:=db_name][,Country:=Partner];dt[,!"Partner"]
}
scores <- rbindlist(list(
 read_score_long(file.path(GH,"data/monthly/gdelt_scores.csv"),"GDELT"),
 read_score_long(file.path(GH,"data/monthly/icews_scores.csv"),"ICEWS"),
 read_score_long(file.path(GH,"data/monthly/phoenix_scores.csv"),"Phoenix")),fill=TRUE,use.names=TRUE)
ts <- fread(file.path(GH,"data/monthly/tsinghua_scores.csv"));setnames(ts,sub("^\ufeff","",names(ts)))
ts[,YearMonth:=as.Date(paste0(YearMonth,"-01"))]
setnames(ts,c("Country","YearMonth","Score"),c("Country","YearMonth","Pol_Agg"),skip_absent=TRUE);ts[,db:="Tsinghua"]
scores <- rbindlist(list(scores,ts),fill=TRUE,use.names=TRUE)
panel_db <- merge(panel,scores,by=c("Country","YearMonth"),all.x=TRUE);setorder(panel_db,db,ISO,YearMonth)
mkz <- function(x){mu<-mean(x,na.rm=TRUE);sg<-sd(x,na.rm=TRUE);if(is.na(sg)||sg==0)rep(NA_real_,length(x))else(x-mu)/sg}
ar1 <- function(x){if(sum(!is.na(x))<12)return(rep(NA_real_,length(x)));f<-tryCatch(arima(x,order=c(1,0,0),include.mean=TRUE),error=function(e)NULL);if(is.null(f))rep(NA_real_,length(x))else as.vector(residuals(f))}
panel_db[,PolZ_Agg:=mkz(Pol_Agg),by=.(db,ISO)];panel_db[,PolZ_CHN_Partner:=mkz(Pol_CHN_Partner),by=.(db,ISO)];panel_db[,PolZ_Partner_CHN:=mkz(Pol_Partner_CHN),by=.(db,ISO)]
panel_db[,dPol_Agg:=Pol_Agg-shift(Pol_Agg,1,type="lag"),by=.(db,ISO)];panel_db[db=="Tsinghua",PolZ_Agg:=mkz(dPol_Agg),by=ISO]
panel_db[db=="Tsinghua",`:=`(PolZ_CHN_Partner=NA_real_,PolZ_Partner_CHN=NA_real_)]
panel_db[,u_Agg:=ar1(PolZ_Agg),by=.(db,ISO)];panel_db[,u_CHN_Partner:=ar1(PolZ_CHN_Partner),by=.(db,ISO)];panel_db[,u_Partner_CHN:=ar1(PolZ_Partner_CHN),by=.(db,ISO)]
panel_db[db=="Tsinghua",u_Agg:=PolZ_Agg]
for(v in c("u_Agg","u_CHN_Partner","u_Partner_CHN"))for(h in 1:6)panel_db[,(paste0(v,"_L",h)):=shift(get(v),n=h,type="lag"),by=.(db,ISO)]
CONTROLS<-c("ln_GDP_product","ln_ER","FTA_Dummy");SHOCKS<-list(Total="u_Agg",Export="u_CHN_Partner",Import="u_Partner_CHN")
run_one <- function(dt,trade,shock,h,db,spec){
 x<-if(h==0)shock else paste0(shock,"_L",h);if(!x%in%names(dt))return(NULL)
 dd<-dt[!is.na(get(trade))&!is.na(get(x))&!is.na(ln_GDP_product)&!is.na(ln_ER)&!is.na(FTA_Dummy)]
 if(nrow(dd)<50)return(NULL)
 f<-fepois(as.formula(sprintf("%s~%s+%s|ISO+YearMonth",trade,x,paste(CONTROLS,collapse="+"))),data=dd,cluster=~ISO,glm.iter=100)
 ct<-coeftable(f);if(!x%in%rownames(ct))return(NULL)
 data.table(db=db,spec=spec,trade=trade,h=h,Est=ct[x,"Estimate"],SE=ct[x,"Std. Error"],pv=ct[x,"Pr(>|z|)"],n=nrow(dd))
}
res<-list()
for(db in c("GDELT","ICEWS","Phoenix","Tsinghua")){
 DB_LABEL <- db; dt<-panel_db[db==DB_LABEL]
 for(sn in names(SHOCKS)){
  shock<-SHOCKS[[sn]];if(db=="Tsinghua"&&sn!="Total")shock<-"u_Agg";if(!shock%in%names(dt))next
  prefix<-switch(db,GDELT="GD",ICEWS="IW",Phoenix="PH",Tsinghua="TS");spec<-paste(prefix,sn,sep="-")
  for(trade in c("Trade_Total","Trade_Exports","Trade_Imports"))for(h in 0:6){r<-run_one(dt,trade,shock,h,db,spec);if(!is.null(r))res[[length(res)+1]]<-r}
 }
}
R<-rbindlist(res);R[,cum:=sum(Est,na.rm=TRUE),by=.(db,spec,trade)];fwrite(R,file.path(OUT,"lp_irf_all.csv"))
cat("rows",nrow(R),"expected 210; max horizons",paste(range(R$h),collapse="-"),"\n");print(R[,.N,by=db])
