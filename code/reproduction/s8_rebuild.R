cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
RDS <- file.path(REPO, "data", "analysis", "s8")
sh <- as.data.table(readRDS(file.path(RDS,"shift_indices.rds"))); fo <- as.data.table(readRDS(file.path(RDS,"form_indices.rds")))
panel <- fread(file.path(GH,"data/analysis/panel_clean.csv")); setnames(panel,sub("^\ufeff","",names(panel))); panel[,month:=as.Date(month)]
gd <- rbind(sh,fo)[DB=="GDELT",.(Country,month,Score=Index_Value,label)]
res <- list()
for(lb in sort(unique(gd$label))){
 df <- gd[label==lb]
 for(dedup in c(FALSE,TRUE)){
  dd <- if(dedup) unique(df,by=c("Country","month")) else df
  m <- merge(panel,dd,by=c("Country","month"),all=FALSE)[!is.na(Score)&!is.na(Trade_Total)]
  if(nrow(m)<200) next
  fit <- feglm(Trade_Total~Score+ln_GDP_product+ln_ER+FTA_Dummy|Country+month,data=m,family=quasipoisson)
  cf <- coef(fit)["Score"]; sv <- se(fit)["Score"]
  res[[length(res)+1]] <- data.table(Variant=lb,Deduplicated=dedup,Coefficient=as.numeric(cf),SE=as.numeric(sv),P=2*pnorm(-abs(cf/sv)),N=nrow(m),Countries=uniqueN(m$Country))
 }
}
R <- rbindlist(res); fwrite(R,file.path(OUT,"s8_rebuilt_all.csv")); print(R)
F <- R[Deduplicated==TRUE]; F[,Note:=sprintf("Complete cases after joining variant scores to the released panel; conventional quasi-Poisson SE; N=%d",N)]
fwrite(F,file.path(OUT,"s8_final.csv"))
cat("unique labels:",length(unique(gd$label)),"; final rows:",nrow(F),"; N range:",paste(range(F$N),collapse="-"),"\n")
