# Static single-page dashboard (plain HTML/CSS/JS, no build step).
# Served by nginx; no npm, no bundler.
FROM public.ecr.aws/nginx/nginx:1.27-alpine

# Drop the default server config so we can serve index.html at /.
COPY index.html /usr/share/nginx/html/index.html

EXPOSE 80

# nginx base image already defines the right CMD; keep it.
