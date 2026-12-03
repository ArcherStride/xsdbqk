## ===========================================================================
## 00_paths.R -- path, option and session helpers shared by the R2 replication
##               scripts.
##
## Every script in this folder runs with repository-relative paths.  The data
## root is found automatically (see r2_data_dir) and can always be overridden:
##
##   Rscript code/r2/m5_run_all.R --data /path/to/data --out /path/to/outputs
##
## Environment fallbacks: R2_DATA_DIR, R2_OUT_DIR.
## ===========================================================================

r2_script_dir <- function() {
  cmd <- commandArgs(trailingOnly = FALSE)
  f <- sub("^--file=", "", cmd[grepl("^--file=", cmd)][1])
  if (length(f) == 0 || is.na(f)) return(normalizePath(getwd()))
  dirname(normalizePath(f))
}

## --key=value, --key value, or bare --flag
r2_args <- function() {
  a <- commandArgs(trailingOnly = TRUE)
  out <- list()
  i <- 1L
  while (i <= length(a)) {
    if (grepl("^--[A-Za-z0-9_.-]+=", a[i])) {
      k <- sub("=.*$", "", sub("^--", "", a[i]))
      v <- sub("^[^=]*=", "", a[i])
    } else if (grepl("^--[A-Za-z0-9_.-]+$", a[i])) {
      k <- sub("^--", "", a[i])
      v <- TRUE
      if (i < length(a) && !grepl("^--", a[i + 1L])) {
        v <- a[i + 1L]
        i <- i + 1L
      }
    } else {
      i <- i + 1L
      next
    }
    out[[k]] <- v
    i <- i + 1L
  }
  out
}

r2_opt <- function(name, default = NULL, args = r2_args()) {
  if (!is.null(args[[name]])) return(args[[name]])
  env <- Sys.getenv(paste0("R2_", toupper(gsub("[.-]", "_", name))), "")
  if (nzchar(env)) return(env)
  default
}

## Data root: argument > R2_DATA_DIR > code/data > ../data > ../../data > cwd/data
r2_data_dir <- function(args = r2_args(), required = "panel/prep_panel_fair.rds") {
  code <- r2_script_dir()
  cand <- c(r2_opt("data", NULL, args), Sys.getenv("R2_DATA_DIR", ""),
            file.path(code, "data"), file.path(code, "..", "data"),
            file.path(code, "..", "..", "data"), file.path(getwd(), "data"))
  cand <- unique(Filter(function(x) !is.null(x) && nzchar(x), cand))
  hit <- cand[file.exists(file.path(cand, required))]
  if (length(hit) == 0L) {
    stop("cannot locate the replication data root (looked for '", required, "' in:\n  ",
         paste(cand, collapse = "\n  "),
         "\nPass --data <dir> or set R2_DATA_DIR.", call. = FALSE)
  }
  normalizePath(hit[1])
}

r2_out_dir <- function(args = r2_args(), default = NULL) {
  o <- r2_opt("out", NULL, args)
  if (is.null(o)) o <- if (!is.null(default)) default else file.path(r2_script_dir(), "..", "outputs")
  dir.create(o, recursive = TRUE, showWarnings = FALSE)
  normalizePath(o)
}

r2_need_pkgs <- function(pkgs) {
  miss <- pkgs[!vapply(pkgs, requireNamespace, logical(1), quietly = TRUE)]
  if (length(miss) > 0L) {
    stop("missing R packages: ", paste(miss, collapse = ", "),
         "\ninstall with install.packages(c(",
         paste0('"', miss, '"', collapse = ", "), "))", call. = FALSE)
  }
  invisible(TRUE)
}

r2_sha256 <- function(path) {
  if (requireNamespace("digest", quietly = TRUE)) {
    return(digest::digest(file = path, algo = "sha256"))
  }
  unname(tools::md5sum(path))
}

## Session / provenance block written next to the outputs.
r2_session_lines <- function(data_dir, inputs = character(0)) {
  pk <- c("fixest", "data.table", "haven", "jsonlite")
  pk <- pk[vapply(pk, requireNamespace, logical(1), quietly = TRUE)]
  lines <- c(
    paste0("r_version: ", R.version.string),
    paste0("platform: ", R.version$platform),
    paste0("packages: ", paste(sprintf("%s %s", pk,
                                       vapply(pk, function(p)
                                         as.character(utils::packageVersion(p)), "")),
                               collapse = "; ")),
    paste0("data_dir: ", data_dir),
    paste0("started: ", format(Sys.time(), "%Y-%m-%d %H:%M:%S"))
  )
  if (length(inputs) > 0L) {
    lines <- c(lines, "inputs_sha256:",
               paste0("  ", basename(inputs), "  ", vapply(inputs, r2_sha256, "")))
  }
  lines
}

r2_write_lines <- function(x, path) writeLines(x, con = path, useBytes = FALSE)
