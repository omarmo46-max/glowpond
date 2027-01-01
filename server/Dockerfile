FROM node:22-slim
RUN apt-get update && apt-get install -y openssl ffmpeg
WORKDIR /app
COPY package.json package-lock.json ./
RUN npm ci
COPY . .
RUN npm run build
CMD ["sh","-c","npx prisma db push --skip-generate && npm start"]
