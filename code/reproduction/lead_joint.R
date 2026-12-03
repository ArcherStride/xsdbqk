cmd_args <- commandArgs(trailingOnly = FALSE)
file_arg <- sub("^--file=", "", cmd_args[grepl("^--file=", cmd_args)][1])
REPO <- Sys.getenv("EVENTDB_REPO", unset = normalizePath(file.path(dirname(normalizePath(file_arg)), "..", "..")))
suppressPackageStartupMessages({library(fixest); library(data.table)})
OUT <- file.path(REPO, "outputs", "reproduction")
dir.create(OUT, recursive = TRUE, showWarnings = FALSE)
GH <- REPO
PD <- as.data.table(readRDS(file.path(GH,"data/analysis/prep_panel_fair.rds"))$pd)
g <- PD[db=="GDELT"]
fit <- fepois(Trade_Total ~ u_Agg_F3 + u_Agg_F2 + u_Agg_F1 + ln_GDP_product + ln_ER + FTA_Dummy | ISO + YearMonth,
              data=g, cluster=~ISO, glm.iter=100)
w <- fixest::wald(fit,keep="^(u_Agg_F1|u_Agg_F2|u_Agg_F3)$",print=FALSE)
cat("fixest version:",as.character(packageVersion("fixest")),"\n")
cat("wald p:",w$p," stat:",w$stat," df1:",w$df1," df2:",w$df2,"\n")
print(w)
ct <- coeftable(fit); print(ct)
b <- coef(fit)[c("u_Agg_F3","u_Agg_F2","u_Agg_F1")]
V <- vcov(fit)[names(b),names(b)]
chi <- as.numeric(t(b)%*%solve(V,b)); cat("manual chi2:",chi," df=3 p:",pchisq(chi,3,lower.tail=FALSE),"\n")
res <- data.table(term=names(b),estimate=as.numeric(b),se=ct[names(b),"Std. Error"],p=ct[names(b),"Pr(>|z|)"],
                  n=nobs(fit),clusters=uniqueN(g$ISO),wald_p=w$p,wald_stat=w$stat,wald_df1=w$df1,wald_df2=w$df2,
                  manual_chi2=chi,manual_p=pchisq(chi,3,lower.tail=FALSE))
fwrite(res,file.path(OUT,"lead_joint_repro.csv"))
