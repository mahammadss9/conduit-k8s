# Frontend image: React app built with Vite, served by nginx.
# Build context = repository root.

# ---- stage 1: build static files ----
FROM node:22-alpine AS build
WORKDIR /app
COPY package.json package-lock.json ./
COPY backend/package.json backend/
COPY frontend/package.json frontend/
RUN npm ci -w frontend && npm cache clean --force
COPY frontend/ frontend/
RUN npm run build -w frontend

# ---- stage 2: tiny runtime image (only static files + nginx) ----
FROM nginx:stable-alpine
COPY deploy/docker/nginx.conf /etc/nginx/conf.d/default.conf
COPY --from=build /app/frontend/dist /usr/share/nginx/html
EXPOSE 80
