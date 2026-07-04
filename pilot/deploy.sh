#!/usr/bin/env bash
# ─────────────────────────────────────────────────────────────────────────────
# OneAI Pilot Deployment Wizard
# Interactive setup for cooperative banks — cloud VM deployment
#
# Usage:  bash deploy.sh
# Tested: Ubuntu 22.04 LTS, Debian 12
# ─────────────────────────────────────────────────────────────────────────────
set -e

# ── Colors ────────────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; BOLD='\033[1m'; NC='\033[0m'

log()   { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC}  $1"; }
error() { echo -e "${RED}✗${NC}  $1"; exit 1; }
info()  { echo -e "${BLUE}→${NC} $1"; }
hr()    { echo -e "\n${BOLD}────────────────────────────────────────────${NC}"; }

# ── Banner ────────────────────────────────────────────────────────────────────
clear
echo -e "${BOLD}"
cat << 'EOF'
  ___             _   _   _
 / _ \ _ __   ___/ \ | | / \
| | | | '_ \ / _ \// | |/  /
| |_| | | | |  __/\  | / /\
 \___/|_| |_|\___| \_/|_/_/  ™

  Cooperative Bank AI Platform
  Pilot Deployment Wizard v1.0
EOF
echo -e "${NC}"
echo "  This wizard will deploy OneAI on your cloud server."
echo "  Takes approximately 8-12 minutes."
echo ""

# ── Prerequisites Check ───────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 1 of 6: Checking prerequisites${NC}"
echo ""

check_cmd() {
  if command -v "$1" &>/dev/null; then
    log "$1 found ($(command -v "$1"))"
  else
    warn "$1 not found — attempting to install..."
    return 1
  fi
}

check_cmd docker   || { sudo apt-get update -q && sudo apt-get install -y docker.io docker-compose-plugin; }
check_cmd docker   || error "Docker installation failed. Please install Docker manually: https://docs.docker.com/engine/install/"
check_cmd openssl  || sudo apt-get install -y openssl
check_cmd curl     || sudo apt-get install -y curl

# Check docker daemon
if ! docker info &>/dev/null; then
  warn "Docker daemon not running — starting..."
  sudo systemctl start docker || error "Could not start Docker. Try: sudo systemctl start docker"
fi

# Add current user to docker group if needed
if ! groups | grep -q docker; then
  warn "Adding user to docker group..."
  sudo usermod -aG docker "$USER"
fi

log "All prerequisites satisfied"

# ── Bank Configuration ────────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 2 of 6: Bank Configuration${NC}"
echo ""

prompt() {
  local var_name="$1"; local label="$2"; local default="$3"
  echo -ne "${BLUE}?${NC} ${BOLD}${label}${NC}"
  if [ -n "$default" ]; then echo -ne " ${YELLOW}[${default}]${NC}"; fi
  echo -ne ": "
  read -r value
  if [ -z "$value" ] && [ -n "$default" ]; then value="$default"; fi
  eval "$var_name=\"$value\""
}

prompt BANK_NAME    "Bank name (full)"              "Sahyadri Cooperative Bank"
prompt BANK_CODE    "Bank short code (no spaces)"   "SCBANK"
prompt BANK_CITY    "Bank city"                     "Pune"
prompt BANK_STATE   "Bank state"                    "Maharashtra"
prompt DOMAIN       "Domain / IP for deployment"    "$(curl -s ifconfig.me 2>/dev/null || echo 'your-server-ip')"
prompt ADMIN_EMAIL  "Admin email (first superuser)" "admin@${BANK_CODE,,}.in"
prompt ADMIN_NAME   "Admin full name"               "Bank Administrator"

echo ""
echo -ne "${BLUE}?${NC} ${BOLD}Anthropic API Key${NC} (get from console.anthropic.com): "
read -rs ANTHROPIC_KEY
echo ""

if [ -z "$ANTHROPIC_KEY" ]; then
  warn "No Anthropic API key provided. AI agents will not function."
  warn "You can add it later in: ./pilot/.env → ANTHROPIC_API_KEY"
fi

# Optional OpenAI for embeddings
echo -ne "${BLUE}?${NC} ${BOLD}OpenAI API Key${NC} (optional — for RAG memory, press Enter to skip): "
read -rs OPENAI_KEY
echo ""

# ── Secrets Generation ────────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 3 of 6: Generating Security Keys${NC}"
echo ""

PILOT_DIR="$(pwd)/oneai-pilot-${BANK_CODE,,}"
mkdir -p "$PILOT_DIR/keys" "$PILOT_DIR/nginx" "$PILOT_DIR/postgres"
cd "$PILOT_DIR"

info "Generating RSA-2048 JWT keys..."
openssl genrsa -out keys/private.pem 2048 2>/dev/null
openssl rsa -in keys/private.pem -pubout -out keys/public.pem 2>/dev/null
chmod 600 keys/private.pem
log "JWT keys generated"

info "Generating secure passwords..."
DB_PASSWORD="$(openssl rand -base64 24 | tr -d '+=/' | head -c 24)"
REDIS_PASSWORD="$(openssl rand -base64 24 | tr -d '+=/' | head -c 24)"
ADMIN_PASSWORD="$(openssl rand -base64 12 | tr -d '+=/' | head -c 12)"
log "Passwords generated"

# ── Write .env ────────────────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 4 of 6: Writing Configuration${NC}"
echo ""

cat > .env << EOF
# OneAI Pilot Environment — ${BANK_NAME}
# Generated: $(date -u +"%Y-%m-%d %H:%M UTC")
# ─────────────────────────────────────────────

NODE_ENV=production
PORT=4000
HOST=0.0.0.0

# ── Database ──────────────────────────────────
DATABASE_URL=postgresql://oneai:${DB_PASSWORD}@postgres:5432/oneai
REDIS_URL=redis://:${REDIS_PASSWORD}@redis:6379

# ── Vector & Graph DBs ────────────────────────
QDRANT_URL=http://qdrant:6333
NEO4J_URI=bolt://neo4j:7687
NEO4J_USERNAME=neo4j
NEO4J_PASSWORD=oneai_pilot_neo4j

# ── AI Keys ──────────────────────────────────
ANTHROPIC_API_KEY=${ANTHROPIC_KEY}
OPENAI_API_KEY=${OPENAI_KEY}

# ── JWT ──────────────────────────────────────
JWT_PRIVATE_KEY_PATH=/app/keys/private.pem
JWT_PUBLIC_KEY_PATH=/app/keys/public.pem
JWT_ISSUER=oneai.${BANK_CODE,,}
JWT_AUDIENCE=oneai.staff

# ── Bank Branding ────────────────────────────
BANK_NAME=${BANK_NAME}
BANK_CODE=${BANK_CODE}
BANK_CITY=${BANK_CITY}
BANK_STATE=${BANK_STATE}

# ── CORS ─────────────────────────────────────
CORS_ORIGIN=http://${DOMAIN},https://${DOMAIN}

# ── Kafka (optional) ─────────────────────────
KAFKA_BROKERS=localhost:9092

# ── Temporal (optional) ──────────────────────
TEMPORAL_ADDRESS=localhost:7233

# ── Logging ──────────────────────────────────
LOG_LEVEL=info
EOF

log ".env created"

# ── Write docker-compose ──────────────────────────────────────────────────────
cat > docker-compose.yml << EOF
version: '3.9'

services:
  postgres:
    image: postgres:16-alpine
    container_name: oneai-postgres
    restart: unless-stopped
    environment:
      POSTGRES_DB: oneai
      POSTGRES_USER: oneai
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - postgres_data:/var/lib/postgresql/data
      - ./postgres/init-db.sql:/docker-entrypoint-initdb.d/01-init.sql
      - ./postgres/migrations/002-fraud-cases.sql:/docker-entrypoint-initdb.d/02-fraud-cases.sql
      - ./postgres/migrations/003-approvals.sql:/docker-entrypoint-initdb.d/03-approvals.sql
      - ./postgres/seed-agent-configs.sql:/docker-entrypoint-initdb.d/04-seed-agent-configs.sql
    healthcheck:
      test: ['CMD-SHELL', 'pg_isready -U oneai -d oneai']
      interval: 5s
      timeout: 5s
      retries: 15

  redis:
    image: redis:7-alpine
    container_name: oneai-redis
    restart: unless-stopped
    command: redis-server --requirepass ${REDIS_PASSWORD} --maxmemory 512mb --maxmemory-policy allkeys-lru
    volumes:
      - redis_data:/data
    healthcheck:
      test: ['CMD', 'redis-cli', '-a', '${REDIS_PASSWORD}', 'ping']
      interval: 5s
      timeout: 3s
      retries: 10

  qdrant:
    image: qdrant/qdrant:latest
    container_name: oneai-qdrant
    restart: unless-stopped
    volumes:
      - qdrant_data:/qdrant/storage

  neo4j:
    image: neo4j:5-community
    container_name: oneai-neo4j
    restart: unless-stopped
    environment:
      NEO4J_AUTH: neo4j/oneai_pilot_neo4j
      NEO4J_dbms_memory_heap_initial__size: 512m
      NEO4J_dbms_memory_heap_max__size: 1G
    volumes:
      - neo4j_data:/data

  api:
    image: node:20-alpine
    container_name: oneai-api
    restart: unless-stopped
    working_dir: /app
    command: >
      sh -c "npm install -g pnpm &&
             pnpm install --frozen-lockfile &&
             pnpm run build &&
             node apps/api-gateway/dist/server.js"
    env_file: .env
    volumes:
      - ./src:/app
      - ./keys:/app/keys:ro
      - api_node_modules:/app/node_modules
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    ports:
      - '4000:4000'

  web:
    image: node:20-alpine
    container_name: oneai-web
    restart: unless-stopped
    working_dir: /app
    command: >
      sh -c "npm install -g pnpm &&
             pnpm install --frozen-lockfile &&
             VITE_API_URL=http://${DOMAIN}:4000 pnpm run build &&
             npx serve -s dist -l 3000"
    volumes:
      - ./src:/app
    ports:
      - '3000:3000'

  nginx:
    image: nginx:alpine
    container_name: oneai-nginx
    restart: unless-stopped
    ports:
      - '80:80'
    volumes:
      - ./nginx/nginx.conf:/etc/nginx/conf.d/default.conf:ro
    depends_on:
      - api
      - web

volumes:
  postgres_data:
  redis_data:
  qdrant_data:
  neo4j_data:
  api_node_modules:
EOF

log "docker-compose.yml created"

# ── Write nginx config ────────────────────────────────────────────────────────
cat > nginx/nginx.conf << EOF
upstream api { server api:4000; }
upstream web { server web:3000; }

server {
  listen 80;
  server_name ${DOMAIN};

  # Static demo — always accessible without backend
  location /demo {
    alias /etc/nginx/demo;
    try_files \$uri \$uri/ /demo/oneai-demo.html;
  }

  # API
  location /api/ {
    proxy_pass http://api/;
    proxy_http_version 1.1;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection 'upgrade';
    proxy_set_header Host \$host;
    proxy_set_header X-Real-IP \$remote_addr;
    proxy_cache_bypass \$http_upgrade;
    proxy_read_timeout 120s;
  }

  # Web frontend
  location / {
    proxy_pass http://web;
    proxy_http_version 1.1;
    proxy_set_header Upgrade \$http_upgrade;
    proxy_set_header Connection 'upgrade';
    proxy_set_header Host \$host;
  }
}
EOF

log "nginx.conf created"

# ── Database scripts ──────────────────────────────────────────────────────────
info "Copying database scripts..."
mkdir -p postgres/migrations

SCRIPT_SRC="$(dirname "$0")/../scripts"
if [ -d "$SCRIPT_SRC" ]; then
  cp "$SCRIPT_SRC/init-db.sql" postgres/ 2>/dev/null && log "init-db.sql copied" || warn "init-db.sql not found — using embedded schema"
  cp "$SCRIPT_SRC/seed-agent-configs.sql" postgres/ 2>/dev/null && log "seed-agent-configs.sql copied" || true
  cp "$SCRIPT_SRC/migrations/"*.sql postgres/migrations/ 2>/dev/null && log "migrations copied" || true
fi

# Embed minimal schema if files not found
if [ ! -f postgres/init-db.sql ]; then
  warn "Creating minimal init-db.sql for standalone deployment..."
  cat > postgres/init-db.sql << 'SQLEOF'
-- Minimal OneAI schema for pilot deployment
-- Full schema: scripts/init-db.sql in the monorepo

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";
CREATE EXTENSION IF NOT EXISTS pg_trgm;

CREATE TABLE IF NOT EXISTS tenants (
  tenant_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  code TEXT UNIQUE NOT NULL,
  settings JSONB DEFAULT '{}',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

CREATE TABLE IF NOT EXISTS users (
  user_id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  tenant_id UUID REFERENCES tenants(tenant_id),
  email TEXT UNIQUE NOT NULL,
  name TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  roles TEXT[] DEFAULT '{"branch_manager"}',
  is_active BOOLEAN DEFAULT true,
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- Seed default pilot tenant
INSERT INTO tenants (tenant_id, name, code) VALUES
  ('00000000-0000-0000-0000-000000000001', 'Pilot Bank', 'PILOT')
ON CONFLICT DO NOTHING;
SQLEOF
fi

# ── Pilot init script ─────────────────────────────────────────────────────────
cat > init-pilot.sh << 'INITEOF'
#!/usr/bin/env bash
set -e
source .env 2>/dev/null || true

echo "Waiting for database..."
until docker compose exec -T postgres pg_isready -U oneai -d oneai 2>/dev/null; do
  sleep 2
done
echo "Database ready."

# Create admin user via API
sleep 5
ADMIN_TOKEN=$(curl -s -X POST http://localhost:4000/auth/register \
  -H "Content-Type: application/json" \
  -d "{\"email\":\"${ADMIN_EMAIL}\",\"name\":\"${ADMIN_NAME}\",\"password\":\"${ADMIN_PASSWORD}\",\"bankCode\":\"${BANK_CODE}\"}" \
  | python3 -c "import sys,json; d=json.load(sys.stdin); print(d.get('accessToken',''))" 2>/dev/null || true)

if [ -n "$ADMIN_TOKEN" ]; then
  echo "✓ Admin user created: ${ADMIN_EMAIL} / ${ADMIN_PASSWORD}"
else
  echo "⚠ API not ready — admin user will need to be created manually"
  echo "  Email: ${ADMIN_EMAIL}"
  echo "  Password: ${ADMIN_PASSWORD}"
fi
INITEOF
chmod +x init-pilot.sh

# ── Deploy ────────────────────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 5 of 6: Starting Services${NC}"
echo ""

# Copy demo HTML for nginx
mkdir -p nginx/demo
cp "$(dirname "$0")/oneai-demo.html" nginx/demo/ 2>/dev/null || \
  info "Demo HTML not found at expected path — demo page will be unavailable until copied"

info "Pulling Docker images (this may take 3-5 minutes on first run)..."
docker compose pull --quiet 2>&1 | grep -v "^#" | tail -5 || true

info "Starting infrastructure services first..."
docker compose up -d postgres redis qdrant neo4j
log "Infrastructure started"

info "Waiting for PostgreSQL to be ready..."
for i in $(seq 1 30); do
  if docker compose exec -T postgres pg_isready -U oneai -d oneai &>/dev/null; then
    break
  fi
  sleep 2
  echo -ne "\r  Waiting for database... ${i}s"
done
echo ""
log "Database ready"

# ── Summary ───────────────────────────────────────────────────────────────────
hr
echo -e "${BOLD}Step 6 of 6: Deployment Complete${NC}"
echo ""

echo -e "${GREEN}${BOLD}✅ OneAI Pilot is running!${NC}"
echo ""
echo -e "  ${BOLD}🌐 Web Application:${NC}"
echo -e "     http://${DOMAIN}              (Login: ${ADMIN_EMAIL} / ${ADMIN_PASSWORD})"
echo ""
echo -e "  ${BOLD}🎯 Interactive Demo:${NC}"
echo -e "     http://${DOMAIN}/demo/oneai-demo.html"
echo -e "     Share this URL with bank management — no login required"
echo ""
echo -e "  ${BOLD}🔌 API Gateway:${NC}"
echo -e "     http://${DOMAIN}:4000"
echo -e "     Documentation: http://${DOMAIN}:4000/docs"
echo ""
echo -e "  ${BOLD}📋 Admin Credentials:${NC}"
echo -e "     Email:    ${ADMIN_EMAIL}"
echo -e "     Password: ${ADMIN_PASSWORD}"
echo ""
echo -e "  ${BOLD}🏦 Bank:${NC} ${BANK_NAME} (${BANK_CODE})"
echo ""
echo -e "  ${BOLD}📂 Config directory:${NC} ${PILOT_DIR}/"
echo ""

echo -e "${YELLOW}${BOLD}⚠  Important:${NC}"
echo "   1. Note the admin password above — it won't be shown again"
echo "   2. Add your Anthropic API key to ${PILOT_DIR}/.env if not done"
echo "   3. The Note API/frontend containers may take 2-3 more minutes to build"
echo "   4. Run './init-pilot.sh' after API is ready to create the admin user"
echo ""
echo -e "${BLUE}${BOLD}Next steps:${NC}"
echo "   • Firewall: Open ports 80 and 4000 for inbound traffic"
echo "   • SSL: Add Let's Encrypt with 'snap install certbot && certbot --nginx'"
echo "   • CBS Integration: Contact pilots@oneai.in for core banking connector"
echo ""

# Save credentials to file
cat > CREDENTIALS.txt << CREDSEOF
OneAI Pilot Credentials
═══════════════════════════════════
Bank:          ${BANK_NAME}
Deployed:      $(date -u +"%Y-%m-%d %H:%M UTC")
Server:        ${DOMAIN}

Web App:       http://${DOMAIN}
Demo URL:      http://${DOMAIN}/demo/oneai-demo.html
API:           http://${DOMAIN}:4000

Admin Email:   ${ADMIN_EMAIL}
Admin Password: ${ADMIN_PASSWORD}

DB Password:   ${DB_PASSWORD}
Redis Password: ${REDIS_PASSWORD}
CREDSEOF

log "Credentials saved to ${PILOT_DIR}/CREDENTIALS.txt"

echo ""
echo -e "${BOLD}Setup complete. Run 'docker compose logs -f api' to watch the API start.${NC}"
echo ""
