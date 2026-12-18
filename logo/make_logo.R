# Build the CanSTAR hex logo
#
# from other repo, this is tile 21 of logo9: slate twilight, no eye, two waves
#
# Writes canstar_logo.svg and .png files next to this script
#
# Requires install.packages(c("rsvg", "systemfonts", "textshaping")) and an
# internet connection (to fetch the font).
#
# Fetches the font dynamically without installing it for DFO laptops (I hope!)

name <- "canstar_logo"
png_widths <- c(2000, 1024, 512, 240, 64)

# colours ----------------------------------------------------------------------
sky_top <- "#16263A"
sky_horizon <- "#4A6A86"
sea_upper <- "#2A445E"
sea_lower <- "#172A3E"
border <- "#0A131E"
edge <- "#D9DEE4" # constellation lines
ink <- "#F6F1E6"  # stars and wordmark
leaf <- "#FF5347"

# canvas -----------------------------------------------------------------------
w <- 520
h <- 600
cx <- 260
cy <- 300

# fish constellation -----------------------------------------------------------
# one row per star, in outline order: snout, back, tail, belly
# height is above the fish's midline; r is the star radius
fish <- data.frame(
  x      = c(430, 370, 298, 194, 136, 160, 136, 194, 298, 370),
  height = c(  0,  34,  64,  18,  60,   0, -60, -18, -64, -34),
  r      = c(6.2,   4, 6.2,   4, 7.5,   4, 7.5,   4, 6.2,   4)
)
fish$x <- round(cx + (fish$x - 7 - cx) * 1.1, 1)
fish$y <- round(224 - fish$height * 1.1, 1)
# the same stars shifted by one, i.e. the other end of each edge
ends <- fish[c(2:nrow(fish), 1), ]

leaf_path <- paste0(
  "m-90 2030 45-863a95 95 0 0 0-111-98l-859 151 116-320a65 65 0 0 0-20-73l-941-762 ",
  "212-99a65 65 0 0 0 34-79l-186-572 542 115a65 65 0 0 0 73-38l105-247 423 454a65 6",
  "5 0 0 0 111-57l-204-1052 327 189a65 65 0 0 0 91-27l332-652 332 652a65 65 0 0 0 9",
  "1 27l327-189-204 1052a65 65 0 0 0 111 57l423-454 105 247a65 65 0 0 0 73 38l542-1",
  "15-186 572a65 65 0 0 0 34 79l212 99-941 762a65 65 0 0 0-20 73l116 320-859-151a95",
  " 95 0 0 0-111 98l45 863z"
)

fmt <- function(x) sprintf("%.1f", x)

hex_points <- function(r) {
  a <- (60 * 0:5 - 90) * pi / 180
  data.frame(x = round(cx + r * cos(a), 1), y = round(cy + r * sin(a), 1))
}

points_attr <- function(d) paste(d$x, d$y, sep = ",", collapse = " ")

# background stars -------------------------------------------------------------
# evenly spread quasi-random numbers, so the stars do not clump
halton <- function(i, base) {
  f <- 1
  out <- 0
  while (i > 0) {
    f <- f / base
    out <- out + f * (i %% base)
    i <- i %/% base
  }
  out
}

# shortest distance from a point to any edge of the fish
fish_distance <- function(px, py) {
  dx <- ends$x - fish$x
  dy <- ends$y - fish$y
  t <- pmax(0, pmin(1, ((px - fish$x) * dx + (py - fish$y) * dy) / (dx^2 + dy^2)))
  min(sqrt((px - fish$x - t * dx)^2 + (py - fish$y - t * dy)^2))
}

inside <- function(px, py, poly) {
  nxt <- poly[c(2:nrow(poly), 1), ]
  crosses <- (poly$y > py) != (nxt$y > py)
  at <- poly$x + (py - poly$y) * (nxt$x - poly$x) / (nxt$y - poly$y)
  sum(crosses & px < at, na.rm = TRUE) %% 2 == 1
}

# stars inside the hexagon, clear of the fish and above y_max
background_stars <- function(y_max, n = 160) {
  i <- 11 + seq_len(n)
  d <- data.frame(
    x = 40 + 440 * sapply(i, halton, base = 2),
    y = 50 + 330 * sapply(i, halton, base = 3),
    m = sapply(i, halton, base = 5)
  )
  hexagon <- hex_points(246)
  keep <- mapply(function(px, py) {
    py < y_max && inside(px, py, hexagon) && !inside(px, py, fish) &&
      fish_distance(px, py) >= 20
  }, d$x, d$y)
  d <- d[keep, ]
  d$r <- ifelse(d$m > 0.9, 2.6, ifelse(d$m > 0.6, 1.9, 1.3))
  d
}

# drawing ----------------------------------------------------------------------
wave <- function(y0, phase, fill, amp = 8, wavelength = 260) {
  x <- seq(-20, 540, by = 4)
  y <- y0 + amp * sin(2 * pi * x / wavelength + phase)
  top <- paste0("M", paste0(x, " ", fmt(y), collapse = "L"))
  sprintf('<path d="%sL540 620L-20 620Z" fill="%s"/>', top, fill)
}

# wordmark ---------------------------------------------------------------------
# IBM Plex Sans is downloaded from Google Fonts into R's temporary folder and
# the letters are drawn as shapes, so the font is never installed
plex_files <- function() {
  css <- readLines("https://fonts.googleapis.com/css2?family=IBM+Plex+Sans:wght@500;700",
                   warn = FALSE)
  urls <- unlist(regmatches(css, regexpr("https://[^)]+\\.ttf", css)))
  if (length(urls) != 2) stop("Could not get IBM Plex Sans from Google Fonts")
  files <- file.path(tempdir(), c("plex-500.ttf", "plex-700.ttf"))
  for (i in 1:2) download.file(urls[i], files[i], mode = "wb", quiet = TRUE)
  files
}

# "Can" (weight 500) and "STAR" (weight 700), centred on x with baseline y
wordmark <- function(x, y, size = 70) {
  files <- plex_files()
  parts <- data.frame(text = c("Can", "STAR"), file = files,
                      spacing = c(0.5, 3), gap = c(0, 2))
  letters <- list()
  pen <- 0
  for (i in seq_len(nrow(parts))) {
    s <- textshaping::shape_text(parts$text[i], path = parts$file[i], index = 0,
                                 size = size, res = 72)
    g <- s$shape
    pen <- pen + parts$gap[i]
    at <- pen + g$x_offset + parts$spacing[i] * (seq_len(nrow(g)) - 1)
    for (j in seq_len(nrow(g))) {
      o <- systemfonts::glyph_outline(g$index[j], parts$file[i], 0L, size = size)
      letters <- c(letters, list(list(outline = o, at = at[j])))
    }
    pen <- pen + s$metrics$width + parts$spacing[i] * nrow(g)
  }
  # the spacing after the final R does not count towards the centring
  left <- x - (pen - parts$spacing[2]) / 2
  d <- vapply(letters, function(l) {
    paste(vapply(split(l$outline, l$outline$contour), function(k) {
      paste0("M", paste(sprintf("%.2f %.2f", left + l$at + k$x, y - k$y), collapse = "L"), "Z")
    }, ""), collapse = "")
  }, "")
  sprintf('<path d="%s" fill="%s"/>', paste(d, collapse = ""), ink)
}

logo_svg <- function() {
  upper_wave <- 326
  lower_wave <- 378
  star_scale <- 1.35
  line_width <- 5.2
  gap <- 3

  sky <- sprintf('<rect width="%d" height="%d" fill="url(#sky)"/>', w, h)
  sea <- c(wave(upper_wave, 0.9, sea_upper), wave(lower_wave, 2.6, sea_lower))

  bg <- background_stars(upper_wave - 14)
  bg_stars <- sprintf('<circle cx="%.1f" cy="%.1f" r="%s" fill="%s" opacity="0.45"/>',
                      bg$x, bg$y, bg$r, ink)

  body <- sprintf('<polygon points="%s" fill="%s" opacity="0.12"/>', points_attr(fish), ink)

  # each edge stops short of the stars at both ends
  len <- sqrt((ends$x - fish$x)^2 + (ends$y - fish$y)^2)
  ux <- (ends$x - fish$x) / len
  uy <- (ends$y - fish$y) / len
  g1 <- fish$r * star_scale + gap + line_width / 2
  g2 <- ends$r * star_scale + gap + line_width / 2
  edges <- sprintf(
    paste0('<line x1="%.1f" y1="%.1f" x2="%.1f" y2="%.1f" stroke="%s" ',
           'stroke-width="%s" stroke-linecap="round"/>'),
    fish$x + ux * g1, fish$y + uy * g1, ends$x - ux * g2, ends$y - uy * g2,
    edge, line_width)

  stars <- sprintf('<circle cx="%s" cy="%s" r="%.1f" fill="%s"/>',
                   fish$x, fish$y, fish$r * star_scale, ink)

  maple <- sprintf('<path d="%s" fill="%s" transform="translate(%d,514) scale(0.019)"/>',
                   leaf_path, leaf, cx)

  art <- paste(c(sky, sea, bg_stars, body, edges, stars, maple, wordmark(cx, 448)), collapse = "")

  paste0(
    sprintf(paste0('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 %d %d" ',
                   'width="%d" height="%d"><title>CanSTAR</title><defs>'), w, h, w, h),
    sprintf('<clipPath id="hx"><polygon points="%s"/></clipPath>',
            points_attr(hex_points(254))),
    '<linearGradient id="sky" x1="0" y1="0" x2="0" y2="1">',
    sprintf('<stop offset="0.1" stop-color="%s"/>', sky_top),
    sprintf('<stop offset="0.6" stop-color="%s"/></linearGradient></defs>', sky_horizon),
    sprintf('<polygon points="%s" fill="%s"/>', points_attr(hex_points(275)), border),
    sprintf('<g clip-path="url(#hx)">%s</g></svg>', art))
}

# folder holding this script, whether run with Rscript or source()
script_dir <- function() {
  file <- sub("^--file=", "", grep("^--file=", commandArgs(FALSE), value = TRUE))
  for (f in sys.frames()) if (!is.null(f$ofile)) file <- f$ofile
  if (length(file)) dirname(normalizePath(file[1])) else getwd()
}

out_dir <- script_dir()
svg <- file.path(out_dir, paste0(name, ".svg"))
# the SVG holds no text, so it displays correctly on machines without the font
source_svg <- charToRaw(logo_svg())
rsvg::rsvg_svg(source_svg, svg)
for (px in png_widths) {
  png <- file.path(out_dir, sprintf("%s_%dpx.png", name, px))
  rsvg::rsvg_png(svg, png, width = px)
}
