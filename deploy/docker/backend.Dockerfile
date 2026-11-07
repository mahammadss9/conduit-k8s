# Backend image: Express + Sequelize API.
# Build context = repository root (npm workspaces keep one lockfile in the root).
FROM node:22-alpine

ENV NODE_ENV=production
WORKDIR /app

# Dependencies first -> this layer is cached until package files change.
COPY package.json package-lock.json ./
COPY backend/package.json backend/
COPY frontend/package.json frontend/
RUN npm ci -w backend --omit=dev && npm cache clean --force

COPY backend/ backend/

WORKDIR /app/backend
USER node
EXPOSE 3001
CMD ["node", "index.js"]
