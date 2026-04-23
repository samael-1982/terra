locals {
  frontend_dist_path = "${path.module}/../../../react-front/dist"
  frontend_files     = fileset(local.frontend_dist_path, "**")
}

resource "aws_s3_object" "frontend_files" {
  for_each = { for file in local.frontend_files : file => file }

  bucket = aws_s3_bucket.frontend.id
  key    = each.value
  source = "${local.frontend_dist_path}/${each.value}"
  etag   = filemd5("${local.frontend_dist_path}/${each.value}")

  content_type = lookup(
    {
      html  = "text/html"
      css   = "text/css"
      js    = "application/javascript"
      json  = "application/json"
      png   = "image/png"
      jpg   = "image/jpeg"
      jpeg  = "image/jpeg"
      svg   = "image/svg+xml"
      ico   = "image/x-icon"
      woff  = "font/woff"
      woff2 = "font/woff2"
      ttf   = "font/ttf"
      map   = "application/json"
    },
    lower(element(split(".", each.value), length(split(".", each.value)) - 1)),
    "application/octet-stream"
  )
}