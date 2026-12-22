#' NBA Injury List
#'
#' Returns a dataframe with injury transactions. This function queries data from <https://www.prosportstransactions.com/>
#'
#' @param start_date Date. Minimum date to query data from. (i.e. 2010-12-03). It defaults to 2017-01-01 if not specified.
#' @param end_date Date. Maximum date to query data to. (i.e. 2018-12-14). It defaults to 2018-01-01 if not specified.
#' @param player Character String. Filter data by a specific player. (i.e. Pau Gasol). Note that if only the last name is indicated (i.e. Gasol) it will return results for all players with the same last name. It defaults to blank if not indicated.
#' @param team Character String. The nickname of a unique team to query. (i.e. Lakers). It defaults to blank (all teams) if not indicated.
#'
#' @return A tibble with columns `Date` (transaction date),
#'   `Team` (team nickname), `Acquired` (player acquired, usually
#'   return to lineup), `Relinquished` (player relinquished, usually
#'   pulled out of the lineup) and `Notes` (short description).
#'   A query with no matching transactions returns an empty tibble
#'   with those columns. On failure (including the source serving
#'   a bot-challenge page, which it does to some datacenter IPs)
#'   a message explains why and `NA` is returned, as before.
#'
#' @export
#' @examples
#' \dontrun{
#' nba_injuries(start_date = "2012-01-01",
#'              end_date = "2014-01-01",
#'              player = "Pau Gasol",
#'             team = "Lakers")
#' }
#'
#'

# Parse one prosportstransactions search-results page into raw
# transaction rows. Reports a bot challenge or a missing table
# instead of letting them surface as a generic parse error.
.injuries_parse_page <- function(body) {
  if (grepl("One moment, please", body, fixed = TRUE)) {
    return(list(challenge = TRUE, has_table = FALSE,
                no_results = FALSE, rows = NULL, n_body_rows = 0L))
  }
  doc <- xml2::read_html(body)
  tables <- xml2::xml_find_all(
    doc, paste0("//table[contains(concat(' ', ",
                "normalize-space(@class), ' '), ' datatable ')]"))
  if (!length(tables)) {
    return(list(challenge = FALSE, has_table = FALSE,
                no_results = grepl(
                  "no results|no transactions|0 results",
                  tolower(body)),
                rows = NULL, n_body_rows = 0L))
  }
  trs <- xml2::xml_find_all(tables[[1]], ".//tr")
  cells <- lapply(trs, function(tr) {
    xml2::xml_text(xml2::xml_find_all(tr, "./th|./td"), trim = TRUE)
  })
  cells <- cells[lengths(cells) > 0L]
  if (!length(cells)) {
    return(list(challenge = FALSE, has_table = TRUE,
                no_results = FALSE, rows = NULL, n_body_rows = 0L))
  }
  header <- gsub("[^a-z]", "", tolower(cells[[1]]))
  has_header <- any(grepl("date", header))
  cols <- if (has_header) {
    match(c("date", "team", "acquired", "relinquished", "notes"),
          header)
  } else {
    1:5
  }
  body_rows <- if (has_header) cells[-1] else cells
  page_rows <- lapply(body_rows, function(r) {
    vals <- ifelse(is.na(cols) | cols > length(r), NA_character_,
                   r[pmin(cols, length(r))])
    stats::setNames(as.list(vals),
                    c("Date", "Team", "Acquired", "Relinquished",
                      "Notes"))
  })
  rows <- if (length(page_rows)) {
    do.call(rbind, lapply(page_rows, as.data.frame,
                          stringsAsFactors = FALSE))
  } else {
    NULL
  }
  list(challenge = FALSE, has_table = TRUE, no_results = FALSE,
       rows = rows, n_body_rows = length(body_rows))
}

nba_injuries <- function(start_date = "2017-01-01",
                         end_date = "2018-01-01",
                         player = "",
                         team = "") {

  result <- tryCatch({

    player <- gsub(" ", "+", player, fixed = TRUE)
    team <- gsub(" ", "+", team, fixed = TRUE)

    pages <- list()
    start <- 0L
    repeat {
      url <- paste0(
        "https://www.prosportstransactions.com/basketball/Search/",
        "SearchResults.php?Player=", player, "&Team=", team,
        "&BeginDate=", start_date, "&EndDate=", end_date,
        "&ILChkBx=yes&InjuriesChkBx=yes&PersonalChkBx=yes",
        "&Submit=Search&start=", start)
      req <- httr2::request(url)
      req <- httr2::req_headers(
        req, `User-Agent` = paste0(
          "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) ",
          "AppleWebKit/605.1.15 (KHTML, like Gecko) ",
          "Version/17.4 Safari/605.1.15"))
      req <- httr2::req_timeout(req, 30)
      req <- httr2::req_error(req, is_error = function(resp) FALSE)
      resp <- httr2::req_perform(req)
      if (httr2::resp_status(resp) != 200L) {
        stop(sprintf(paste0("prosportstransactions.com returned ",
                            "HTTP %d (blocked)."),
                     httr2::resp_status(resp)), call. = FALSE)
      }
      page <- .injuries_parse_page(httr2::resp_body_string(resp))
      if (page$challenge) {
        stop(paste0("prosportstransactions.com served a ",
                    "bot-challenge page; injury transactions ",
                    "cannot be read from this network right now."),
             call. = FALSE)
      }
      if (!page$has_table) {
        if (!length(pages) && page$no_results) break
        stop(paste0("prosportstransactions.com response had no ",
                    "transaction table (layout change or block)."),
             call. = FALSE)
      }
      if (!is.null(page$rows)) {
        pages[[length(pages) + 1L]] <- page$rows
      }
      if (page$n_body_rows < 25L) break
      start <- start + 25L
      if (start > 25L * 400L) {
        stop("Injury transaction pagination exceeded 400 pages; ",
             "narrow the date range.", call. = FALSE)
      }
    }

    empty <- data.frame(Date = as.Date(character(0)),
                        Team = character(0),
                        Acquired = character(0),
                        Relinquished = character(0),
                        Notes = character(0),
                        stringsAsFactors = FALSE)
    data <- if (length(pages)) do.call(rbind, pages) else empty
    clean_name <- function(x) {
      x <- trimws(sub("^[^A-Za-z]+", "", trimws(x)))
      x[!nzchar(x)] <- NA_character_
      x
    }
    data$Date <- suppressWarnings(as.Date(
      data$Date,
      tryFormats = c("%Y-%m-%d", "%m/%d/%Y", "%Y/%m/%d",
                     "%b %d, %Y", "%d %b %Y")))
    data$Team <- trimws(data$Team)
    data$Acquired <- clean_name(data$Acquired)
    data$Relinquished <- clean_name(data$Relinquished)
    data$Notes <- trimws(data$Notes)
    data <- data[order(data$Date), ]
    rownames(data) <- NULL
    dplyr::as_tibble(data)

  }, error = function(cond) {
    message("nba_injuries: ", conditionMessage(cond))
    # Choose a return value in case of error
    return(NA)

  })

  return(result)

}
