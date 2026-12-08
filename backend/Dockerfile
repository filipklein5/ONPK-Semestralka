FROM node:20-alpine@sha256:fb4cd12c85ee03686f6af5362a0b0d56d50c58a04632e6c0fb8363f609372293

ENV NODE_ENV=production

WORKDIR /app

COPY package.json package-lock.json ./
ARG NPM_REGISTRY=https://registry.npmjs.org
RUN npm ci --omit=dev --no-audit --no-fund --registry="$NPM_REGISTRY" \
 && node -e "require('express'); require('mongodb')" \
 && npm cache clean --force

COPY --chown=node:node server.js ./

USER node

EXPOSE 8080

CMD ["node", "server.js"]
