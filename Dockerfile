# Image chạy website trên máy chủ của nhóm (QD-13). Cách dùng: README mục "Triển khai bằng Docker".
# Biến NEXT_PUBLIC_* được ghi vào bản build, nên truyền bằng --build-arg; đổi biến thì phải build lại image.

FROM node:22-alpine AS deps
WORKDIR /app
RUN apk add --no-cache libc6-compat
# .npmrc bật legacy-peer-deps; thiếu nó thì npm ci báo package-lock.json không khớp.
COPY package.json package-lock.json .npmrc ./
RUN npm ci

FROM node:22-alpine AS builder
WORKDIR /app
ARG NEXT_PUBLIC_APP_ENV=production
ARG NEXT_PUBLIC_SITE_URL=
ARG NEXT_PUBLIC_SUPABASE_URL=
ARG NEXT_PUBLIC_SUPABASE_ANON_KEY=
ARG NEXT_PUBLIC_DATA_BASE_URL=
ENV NEXT_PUBLIC_APP_ENV=$NEXT_PUBLIC_APP_ENV \
    NEXT_PUBLIC_SITE_URL=$NEXT_PUBLIC_SITE_URL \
    NEXT_PUBLIC_SUPABASE_URL=$NEXT_PUBLIC_SUPABASE_URL \
    NEXT_PUBLIC_SUPABASE_ANON_KEY=$NEXT_PUBLIC_SUPABASE_ANON_KEY \
    NEXT_PUBLIC_DATA_BASE_URL=$NEXT_PUBLIC_DATA_BASE_URL \
    NEXT_OUTPUT=standalone \
    NEXT_TELEMETRY_DISABLED=1
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:22-alpine AS runner
WORKDIR /app
ENV NODE_ENV=production \
    NEXT_TELEMETRY_DISABLED=1 \
    PORT=3000 \
    HOSTNAME=0.0.0.0
RUN addgroup -S -g 1001 nodejs && adduser -S -u 1001 -G nodejs nextjs
COPY --from=builder --chown=nextjs:nodejs /app/.next/standalone ./
COPY --from=builder --chown=nextjs:nodejs /app/.next/static ./.next/static
# public gồm bộ dữ liệu câu (public/data) và font đã chép lúc build (public/fonts).
COPY --from=builder --chown=nextjs:nodejs /app/public ./public
# Font Lexend cho ảnh chia sẻ và icon (src/lib/og-font.ts đọc theo đường dẫn lúc chạy, bản standalone không tự kèm).
COPY --from=builder --chown=nextjs:nodejs /app/node_modules/@fontsource/lexend/files ./node_modules/@fontsource/lexend/files
USER nextjs
EXPOSE 3000
HEALTHCHECK --interval=30s --timeout=5s --start-period=20s --retries=3 \
  CMD wget -qO /dev/null http://127.0.0.1:3000/robots.txt || exit 1
CMD ["node", "server.js"]
