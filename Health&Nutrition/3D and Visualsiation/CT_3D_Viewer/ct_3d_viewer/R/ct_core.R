# ct_core.R - reading DICOM slices, assembling the volume, building 3D surfaces.
# No Shiny code here, so every function can be used or tested on its own.

`%or%` <- function(a, b) if (is.null(a) || length(a) == 0 || all(is.na(a))) b else a

# ---------------------------------------------------------------- DICOM reader
# Reads uncompressed little-endian DICOM, which is what most CT exports use.

LONG_VR <- c("OB", "OW", "OF", "OD", "OL", "SQ", "UC", "UR", "UT", "UN", "OV", "SV", "UV")

TAGS <- c(
  "0008,0016" = "SOPClass",       "0008,0020" = "StudyDate",
  "0008,0060" = "Modality",       "0008,0070" = "Manufacturer",
  "0008,0080" = "Institution",    "0008,0090" = "ReferringPhysician",
  "0008,1030" = "StudyDescription", "0008,103E" = "SeriesDescription",
  "0008,1070" = "Operator",       "0008,1090" = "Model",
  "0010,0010" = "PatientName",    "0010,0020" = "PatientID",
  "0010,0030" = "BirthDate",      "0010,0040" = "Sex",
  "0010,1010" = "Age",            "0018,0050" = "SliceThickness",
  "0018,0060" = "KVP",            "0018,0088" = "SpacingBetweenSlices",
  "0018,1151" = "TubeCurrent",    "0018,1210" = "Kernel",
  "0020,000D" = "StudyUID",       "0020,000E" = "SeriesUID",
  "0020,0011" = "SeriesNumber",   "0020,0012" = "AcquisitionNumber",
  "0020,0013" = "InstanceNumber", "0020,0032" = "Position",
  "0020,0037" = "Orientation",    "0028,0002" = "SamplesPerPixel",
  "0028,0004" = "Photometric",    "0028,0008" = "Frames",
  "0028,0010" = "Rows",           "0028,0011" = "Columns",
  "0028,0030" = "PixelSpacing",   "0028,0100" = "BitsAllocated",
  "0028,0101" = "BitsStored",     "0028,0103" = "Signed",
  "0028,1050" = "WindowCenter",   "0028,1051" = "WindowWidth",
  "0028,1052" = "Intercept",      "0028,1053" = "Slope")

PRIVATE_FIELDS <- c("PatientName", "PatientID", "BirthDate", "Institution",
                    "ReferringPhysician", "Operator", "StudyUID", "SeriesUID")

read_dicom <- function(path) {
  start <- readBin(path, "raw", 132L)
  if (length(start) < 132 || !identical(start[129:132], charToRaw("DICM")))
    stop("not a DICOM file")
  raw <- readBin(path, "raw", file.size(path))
  n <- length(raw)

  b   <- function(p) as.integer(raw[p])
  u16 <- function(p) b(p) + 256L * b(p + 1L)
  u32 <- function(p) sum(as.numeric(raw[p:(p + 3L)]) * c(1, 256, 65536, 16777216))
  tag_at <- function(p) sprintf("%04X,%04X", u16(p), u16(p + 2L))
  UNDEF <- 4294967295

  # Header of one element: tag, value type, length, start of value
  element <- function(p, explicit) {
    tag <- tag_at(p)
    if (startsWith(tag, "FFFE")) return(list(tag = tag, vr = "", len = u32(p + 4L), at = p + 8L))
    if (!explicit)               return(list(tag = tag, vr = "", len = u32(p + 4L), at = p + 8L))
    vr <- rawToChar(raw[(p + 4L):(p + 5L)])
    if (vr %in% LONG_VR) list(tag = tag, vr = vr, len = u32(p + 8L), at = p + 12L)
    else                 list(tag = tag, vr = vr, len = u16(p + 6L), at = p + 8L)
  }
  # Step over a sequence whose length is not declared; returns the next position
  skip_undefined <- function(p, explicit) {
    while (p + 7L <= n) {
      e <- element(p, explicit)
      if (e$tag %in% c("FFFE,E0DD", "FFFE,E00D")) return(e$at)
      p <- if (e$len == UNDEF) skip_undefined(e$at, explicit && e$vr != "UN") else e$at + e$len
    }
    stop("damaged file (sequence never ends)")
  }

  # File meta group (always explicit little endian)
  p <- 133; syntax <- "1.2.840.10008.1.2"
  while (p + 7 <= n && u16(p) == 2L) {
    e <- element(p, TRUE)
    if (e$tag == "0002,0010") {
      v <- raw[seq(e$at, length.out = e$len)]
      syntax <- trimws(rawToChar(v[v != 0]))
    }
    p <- e$at + e$len
  }
  explicit <- switch(syntax, "1.2.840.10008.1.2" = FALSE, "1.2.840.10008.1.2.1" = TRUE,
    stop("compressed or unusual DICOM encoding (", syntax, "); export it again as uncompressed"))

  h <- list(); px <- NULL
  while (p + 7 <= n) {
    e <- element(p, explicit)
    if (e$tag == "7FE0,0010") { px <- e; break }
    if (e$len == UNDEF) { p <- skip_undefined(e$at, explicit && e$vr != "UN"); next }
    name <- TAGS[e$tag]
    if (!is.na(name) && e$len > 0) {
      if (e$at + e$len - 1 > n) stop("file is cut short")
      h[[name]] <- if (name %in% c("SamplesPerPixel", "Rows", "Columns", "BitsAllocated",
                                   "BitsStored", "Signed")) u16(e$at) else {
        v <- raw[seq(e$at, length.out = e$len)]
        trimws(iconv(rawToChar(v[v != 0]), "latin1", "UTF-8"))
      }
    }
    p <- e$at + e$len
  }
  if (is.null(px)) stop("no image inside")

  nums <- function(x) if (is.null(x)) NULL else
    suppressWarnings(as.numeric(strsplit(x, "\\", fixed = TRUE)[[1]]))
  for (f in c("SliceThickness", "SpacingBetweenSlices", "KVP", "TubeCurrent", "SeriesNumber",
              "InstanceNumber", "Position", "Orientation", "Frames", "PixelSpacing",
              "WindowCenter", "WindowWidth", "Intercept", "Slope")) h[[f]] <- nums(h[[f]])

  if ((h$SamplesPerPixel %or% 1) != 1) stop("colour image, not a CT slice")
  if ((h$Frames %or% 1)[1] > 1)        stop("multi-frame file, not supported")
  if (!identical(h$BitsAllocated, 16L)) stop("not a 16-bit image")
  count <- h$Rows * h$Columns
  if (px$at + 2 * count - 1 > n) stop("file is cut short")

  v <- readBin(raw[seq(px$at, length.out = 2 * count)], "integer", count, 2L,
               signed = identical(h$Signed, 1L), endian = "little")
  hu <- as.integer(round(v * (h$Slope %or% 1)[1] + (h$Intercept %or% 0)[1]))
  if (identical(h$Modality, "CT")) hu[hu < -1024L] <- -1024L   # padding outside the scan = air
  h$pixels <- matrix(hu, h$Columns, h$Rows)                    # [column, row]
  h
}

# ------------------------------------------------------------- Loading a folder

cross3 <- function(a, b) c(a[2]*b[3]-a[3]*b[2], a[3]*b[1]-a[1]*b[3], a[1]*b[2]-a[2]*b[1])
unit3  <- function(v) v / sqrt(sum(v^2))

# Reads every file and sorts slices into series. One study often holds several
# series (axial, coronal, sagittal, scout). They must never be stacked together.
load_files <- function(paths, labels = basename(paths), progress = function(i, n) NULL) {
  slices <- list(); skipped <- character()
  for (i in seq_along(paths)) {
    s <- tryCatch(read_dicom(paths[i]), error = function(e) conditionMessage(e))
    if (is.character(s)) skipped <- c(skipped, setNames(s, labels[i]))
    else slices[[length(slices) + 1]] <- s
    progress(i, length(paths))
  }
  key <- vapply(slices, function(s) paste(
    s$SeriesUID %or% "?", s$Rows, s$Columns,
    paste(round(s$PixelSpacing %or% c(1, 1), 3), collapse = "x"),
    paste(round(s$Orientation %or% c(1, 0, 0, 0, 1, 0), 2), collapse = "/")), "")
  groups <- if (length(slices)) unname(split(slices, factor(key, unique(key)))) else list()
  groups <- groups[order(-lengths(groups))]
  list(series = groups, skipped = skipped)
}

plane_of <- function(orientation) {
  o <- orientation %or% c(1, 0, 0, 0, 1, 0)
  c("Sagittal", "Coronal", "Axial")[which.max(abs(cross3(o[1:3], o[4:6])))]
}

series_label <- function(g) {
  s <- g[[1]]
  sprintf("%s - %s, %d layer%s", s$SeriesDescription %or% paste("Series", s$SeriesNumber %or% "?"),
          plane_of(s$Orientation), length(g), if (length(g) == 1) "" else "s")
}

# ------------------------------------------------------------ Building a volume
# The volume is stored as vol[x, y, z] with x: patient right -> left,
# y: front -> back, z: feet -> head, whatever plane the slices were made in.

build_volume <- function(g) {
  s1 <- g[[1]]; notes <- character()
  if (is.null(s1$PixelSpacing)) notes <- c(notes, "Pixel size is missing from the files: sizes are not reliable.")
  o  <- s1$Orientation %or% c(1, 0, 0, 0, 1, 0)
  u  <- unit3(o[1:3]); v <- unit3(o[4:6]); n <- unit3(cross3(u, v))
  ps <- (s1$PixelSpacing %or% c(1, 1))          # row spacing, column spacing

  has_pos <- all(vapply(g, function(s) length(s$Position) == 3, TRUE))
  if (has_pos) {
    ipp <- t(vapply(g, function(s) s$Position, numeric(3)))
  } else {
    gap <- abs((s1$SpacingBetweenSlices %or% s1$SliceThickness %or% 1)[1])
    num <- vapply(g, function(s) (s$InstanceNumber %or% NA_real_)[1], 0)
    if (anyNA(num)) num <- seq_along(g)
    ipp <- outer(rank(num, ties.method = "first") - 1, n * gap)
    notes <- c(notes, "Slice positions are missing: layers were ordered by image number.")
  }
  d <- as.vector(ipp %*% n)
  ord <- order(d); g <- g[ord]; ipp <- ipp[ord, , drop = FALSE]; d <- d[ord]
  dup <- c(FALSE, diff(d) < 0.01)
  if (any(dup)) {
    notes <- c(notes, sprintf("%d repeated layer(s) at the same position were ignored.", sum(dup)))
    g <- g[!dup]; ipp <- ipp[!dup, , drop = FALSE]; d <- d[!dup]
  }
  nk <- length(g)
  step <- if (nk > 1) stats::median(diff(d)) else abs((s1$SpacingBetweenSlices %or% s1$SliceThickness %or% 1)[1])
  if (nk > 2) {
    gaps <- which(diff(d) > 1.5 * step)
    if (length(gaps)) notes <- c(notes, sprintf(
      "About %d layer(s) seem to be missing (%d gap(s)). The 3D view bridges them.",
      sum(round(diff(d)[gaps] / step) - 1), length(gaps)))
  }
  if (nk > 1) {
    drift <- (ipp - ipp[rep(1, nk), ]) - outer(d - d[1], n)
    if (max(abs(drift)) > 1) notes <- c(notes, "The scanner was tilted. The 3D view corrects for it; the re-cut layers do not.")
  }

  # Which patient axis does each image axis follow?
  M <- cbind(u, v, n); ax <- integer(3); A <- abs(M)
  for (r in 1:3) {
    w <- arrayInd(which.max(A), c(3, 3)); ax[w[2]] <- w[1]
    A[w[1], ] <- -1; A[, w[2]] <- -1
  }
  sgn  <- sign(M[cbind(ax, 1:3)])
  nat  <- c(ncol = nrow(g[[1]]$pixels), nrow = ncol(g[[1]]$pixels), nk = nk)
  dims <- integer(3); dims[ax] <- nat
  vol  <- array(0L, dims)
  si <- if (sgn[1] > 0) seq_len(nat[1]) else rev(seq_len(nat[1]))
  sj <- if (sgn[2] > 0) seq_len(nat[2]) else rev(seq_len(nat[2]))
  sk <- if (sgn[3] > 0) seq_len(nat[3]) else rev(seq_len(nat[3]))
  for (k in seq_len(nk)) {
    m <- g[[sk[k]]]$pixels[si, sj, drop = FALSE]
    if (ax[1] > ax[2]) m <- t(m)
    if (ax[3] == 1) vol[k, , ] <- m else if (ax[3] == 2) vol[, k, ] <- m else vol[, , k] <- m
    g[[sk[k]]]$pixels <- NULL
  }

  # Position in mm along each patient axis (for the 2D views)
  pos <- vector("list", 3)
  pos[[ax[1]]] <- (seq_len(nat[1]) - 1) * ps[2]
  pos[[ax[2]]] <- (seq_len(nat[2]) - 1) * ps[1]
  pos[[ax[3]]] <- if (sgn[3] > 0) d - d[1] else rev(d[nk] - d)

  # Volume index -> patient coordinates in mm (used by the 3D view)
  ipp_k <- ipp[sk, , drop = FALSE]
  to_patient <- function(p) {
    i <- p[, ax[1]]; j <- p[, ax[2]]; k <- p[, ax[3]]
    i <- if (sgn[1] > 0) i - 1 else nat[1] - i
    j <- if (sgn[2] > 0) j - 1 else nat[2] - j
    base <- if (nk == 1) ipp_k[rep(1, length(k)), , drop = FALSE] + outer((k - 1) * step * sgn[3], n) else {
      f <- pmin(pmax(floor(k), 1), nk - 1); w <- k - f     # also extends past both ends
      ipp_k[f, , drop = FALSE] * (1 - w) + ipp_k[f + 1, , drop = FALSE] * w
    }
    base + outer(i * ps[2], u) + outer(j * ps[1], v)
  }

  tissue <- apply(vol > -300L, ax[3], sum)
  hdr <- g[[1]]; hdr$pixels <- NULL
  if (sum(tissue > 0) == 0) notes <- c(notes, "No tissue found in this series: every layer is empty.")
  else if (any(tissue == 0)) notes <- c(notes, sprintf("%d layer(s) contain only air.", sum(tissue == 0)))
  if (nk < 20) notes <- c(notes, sprintf("Only %d layer(s): the 3D view shows a thin slab, not the whole anatomy.", nk))
  list(vol = vol, dims = dims, pos = pos, native = ax[3], step = step,
       pixel = ps, to_patient = to_patient, tissue = tissue, header = hdr, notes = notes,
       instance = vapply(g[sk], function(s) (s$InstanceNumber %or% NA_real_)[1], 0))
}

# A good place to start looking: centre of the tissue in the fullest layer
starting_point <- function(V) {
  k <- which.max(V$tissue)
  m <- take_slice(V, V$native, k) > -300L
  other <- setdiff(1:3, V$native); p <- round(V$dims / 2); p[V$native] <- k
  if (any(m)) {
    w <- which(m, arr.ind = TRUE)
    p[other] <- round(colMeans(w))
  }
  as.integer(p)
}

take_slice <- function(V, axis, k) {
  m <- if (axis == 1) V$vol[k, , ] else if (axis == 2) V$vol[, k, ] else V$vol[, , k]
  matrix(m, V$dims[-axis][1], V$dims[-axis][2])
}

# Slice as a matrix evenly spaced in mm (re-cut planes are interpolated between layers)
display_slice <- function(V, axis, k) {
  m <- take_slice(V, axis, k); other <- setdiff(1:3, axis)
  x <- V$pos[[other[1]]]; y <- V$pos[[other[2]]]
  even <- function(m, p) {
    n <- length(p); if (n < 2) return(m)
    q <- seq(p[1], p[n], length.out = max(n, round((p[n] - p[1]) / min(V$pixel))))
    f <- pmin(findInterval(q, p), n - 1L); w <- (q - p[f]) / (p[f + 1] - p[f])
    m[f, , drop = FALSE] * (1 - w) + m[f + 1, , drop = FALSE] * w
  }
  if (axis != V$native) {
    if (other[1] == V$native) m <- even(m, x) else m <- t(even(t(m), y))
  }
  half <- function(p) if (length(p) > 1) stats::median(diff(p)) / 2 else V$step / 2
  list(z = m, x = range(x) + c(-1, 1) * half(x), y = range(y) + c(-1, 1) * half(y))
}

to_gray <- function(m, center, width) {
  g <- (m - (center - width / 2)) / width
  g[g < 0] <- 0; g[g > 1] <- 1
  g
}

# ------------------------------------------------------------------ 3D surfaces

# Shrinks the volume by averaging blocks of f voxels along each axis
shrink <- function(V, limit) {
  f <- pmax(1L, as.integer(ceiling(V$dims / limit)))
  # keep voxels roughly cubic: do not thin out layers that are already far apart
  mm <- vapply(1:3, function(a) if (V$dims[a] > 1) diff(range(V$pos[[a]])) / (V$dims[a] - 1) else V$step, 0)
  target <- max(mm * f)
  f <- pmin(pmax(f, as.integer(floor(target / mm + 1e-6))), pmax(1L, V$dims %/% 2L))
  f[V$dims < 4] <- 1L
  a <- V$vol
  avg <- function(a, f) {                      # average along the first dimension, rotate dims
    d <- dim(a); m <- d[1] %/% f
    if (f > 1) {
      if (d[1] %% f) a <- a[seq_len(m * f), , , drop = FALSE]
      a <- array(colMeans(array(a, c(f, m * d[2] * d[3]))), c(m, d[2], d[3]))
    }
    aperm(a, c(2, 3, 1))
  }
  for (r in 1:3) a <- avg(a, f[r])
  list(a = a, f = f)
}

# level: HU threshold. Returns a closed, outward-facing triangle mesh in patient mm.
build_surface <- function(V, level, limit = 160, smooth = 8, min_part = 0.01, upper = Inf) {
  s <- shrink(V, limit); a <- s$a; f <- s$f; d <- dim(a)
  if (is.finite(upper)) a <- pmin(a, 2 * upper - a)          # keep only level..upper
  p <- array(min(-1024, level - 500), d + 2L)                # border of air closes the surface
  p[1 + seq_len(d[1]), 1 + seq_len(d[2]), 1 + seq_len(d[3])] <- a
  p[p == level] <- level + 0.01
  if (max(p) <= level) return(NULL)
  net <- surface_net(p, level); P <- net$v; FC <- net$f

  # Remove small loose parts (noise)
  if (min_part > 0) {
    lab <- components(nrow(P), FC)
    size <- tabulate(lab[FC[, 1]], nrow(P))
    FC <- FC[size[lab[FC[, 1]]] >= min_part * max(size), , drop = FALSE]
  }
  used <- sort(unique(as.vector(FC))); P <- P[used, , drop = FALSE]
  FC <- matrix(match(FC, used), ncol = 3)

  # Shrunken index -> original index -> patient mm
  idx <- sweep(sweep(P - 1, 2, f, "*"), 2, (f - 1) / 2, "-")
  P <- V$to_patient(idx)
  if (smooth > 0) P <- smooth_mesh(P, FC, smooth)
  # to_patient can mirror space; make sure the outside is still the outside
  if (mesh_volume(P, FC) < 0) FC <- FC[, c(1, 3, 2), drop = FALSE]
  list(v = P, f = FC, level = level, voxel = f)
}

tri_normal <- function(P, FC) {
  a <- P[FC[, 2], , drop = FALSE] - P[FC[, 1], , drop = FALSE]
  b <- P[FC[, 3], , drop = FALSE] - P[FC[, 1], , drop = FALSE]
  cbind(a[, 2]*b[, 3]-a[, 3]*b[, 2], a[, 3]*b[, 1]-a[, 1]*b[, 3], a[, 1]*b[, 2]-a[, 2]*b[, 1])
}

# Surface nets: one point per boundary cell, one four-sided patch per crossed grid
# edge. The result is closed by construction, so it can be 3D printed.
surface_net <- function(p, level) {
  d <- dim(p); inside <- p > level; stride <- c(1, d[1], d[1] * d[2])
  cells <- pts <- quads <- vector("list", 3)
  for (a in 1:3) {
    b <- a %% 3 + 1; c <- b %% 3 + 1
    first <- which(slice.index(p, a) < d[a])
    e <- first[inside[first] != inside[first + stride[a]]]
    x <- arrayInd(e, d); storage.mode(x) <- "double"
    x[, a] <- x[, a] + (level - p[e]) / (p[e + stride[a]] - p[e])
    q <- cbind(e, e - stride[b], e - stride[b] - stride[c], e - stride[c])
    out <- !inside[e]; q[out, ] <- q[out, 4:1]        # face from tissue to air
    cells[[a]] <- as.vector(q); pts[[a]] <- x[rep(seq_along(e), 4), , drop = FALSE]
    quads[[a]] <- q
  }
  id <- unlist(cells); u <- unique(id); k <- match(id, u); n <- tabulate(k, length(u))
  P <- rowsum(do.call(rbind, pts), k, reorder = TRUE) / n
  Q <- matrix(match(do.call(rbind, quads), u), ncol = 4)
  list(v = unname(P), f = rbind(Q[, 1:3, drop = FALSE], Q[, c(1, 3, 4), drop = FALSE]))
}

components <- function(n, FC) {
  e1 <- c(FC[, 1], FC[, 2]); e2 <- c(FC[, 2], FC[, 3]); lab <- seq_len(n)
  repeat {
    a <- lab[e1]; b <- lab[e2]; ne <- a != b
    if (!any(ne)) return(lab)
    a <- a[ne]; b <- b[ne]; hi <- pmax(a, b); lo <- pmin(a, b)
    o <- order(hi, -lo); lab[hi[o]] <- lo[o]
    repeat { l2 <- lab[lab]; if (identical(l2, lab)) break; lab <- l2 }
  }
}

smooth_mesh <- function(P, FC, steps) {                      # Taubin: smooths without shrinking
  n <- nrow(P)
  i <- c(FC[, 1], FC[, 2], FC[, 3], FC[, 2], FC[, 3], FC[, 1])
  j <- c(FC[, 2], FC[, 3], FC[, 1], FC[, 1], FC[, 2], FC[, 3])
  W <- Matrix::sparseMatrix(i, j, x = 1, dims = c(n, n))
  deg <- pmax(Matrix::rowSums(W), 1)
  for (s in seq_len(steps)) for (w in c(0.5, -0.53))
    P <- P + w * (as.matrix(W %*% P) / deg - P)
  P
}

mesh_volume <- function(P, FC) {                             # mm3
  P <- sweep(P, 2, colMeans(P))
  sum(tri_normal(P, FC) * P[FC[, 1], , drop = FALSE]) / 6
}

# Cut the mesh open: keep triangles on one side of a plane across a patient axis
cut_mesh <- function(m, axis, at, keep_above = TRUE) {
  c0 <- (m$v[m$f[, 1], axis] + m$v[m$f[, 2], axis] + m$v[m$f[, 3], axis]) / 3
  m$f <- m$f[if (keep_above) c0 >= at else c0 <= at, , drop = FALSE]
  m
}

write_stl <- function(m, file) {                             # binary STL, mm, standing on z = 0
  P <- m$v; r <- apply(P, 2, range)
  P <- sweep(P, 2, c(mean(r[, 1]), mean(r[, 2]), r[1, 3]))
  n <- tri_normal(P, m$f); n <- n / pmax(sqrt(rowSums(n^2)), 1e-12)
  k <- nrow(m$f)
  x <- t(cbind(n, P[m$f[, 1], , drop = FALSE], P[m$f[, 2], , drop = FALSE], P[m$f[, 3], , drop = FALSE]))
  body <- rbind(matrix(writeBin(as.vector(x), raw(), size = 4, endian = "little"), 48), raw(k), raw(k))
  con <- file(file, "wb"); on.exit(close(con))
  title <- charToRaw("CT surface, units mm")
  writeBin(c(title, raw(80 - length(title))), con)
  writeBin(k, con, size = 4, endian = "little")
  writeBin(as.vector(body), con)
}
