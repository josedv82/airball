#' @importFrom magrittr %>%
#' @importFrom stats ave
#' @importFrom utils head tail
NULL

utils::globalVariables(c("%>%", "Season", "Date", "Team", "Location",
                         "Opponent", "City", "lat", "long", "Year",
                         "Distance", "Acquired", "Relinquished",
                         "capture.output", "group", "Latitude",
                         "Longitude", "d.Latitude", "d.Longitude"))

# Progress messages for long operations (schedule fetch, player
# logs, feature compute). Plain message(), no new dependencies.
# Silence with options(airball.quiet = TRUE); tests and batch jobs
# that capture messages are unaffected otherwise.
airball_progress <- function(...) {
  if (isTRUE(getOption("airball.quiet", FALSE))) return(invisible(NULL))
  message("airball: ", ...)
  invisible(NULL)
}

# Run expr with a start message and an elapsed-time done message,
# so a slow hoopR download never looks like a hang.
with_airball_progress <- function(label, expr) {
  airball_progress(label, " ...")
  started <- Sys.time()
  value <- force(expr)
  airball_progress(label, " done in ",
                   round(as.numeric(difftime(Sys.time(), started,
                                             units = "secs")), 1),
                   "s.")
  value
}
