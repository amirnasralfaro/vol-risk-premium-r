#' Load every project function file
#'
#' @param dir Directory holding the R/ files.
#' @return Invisibly, the paths that were sourced.
source_project <- function(dir = "R") {
  files <- list.files(dir, pattern = "\\.R$", full.names = TRUE)
  files <- files[basename(files) != "source_project.R"]
  # Base R on purpose: purrr is not attached until packages.R is sourced.
  for (f in files) source(f)
  invisible(files)
}
