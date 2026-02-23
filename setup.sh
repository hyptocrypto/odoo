#!/bin/bash
set -e

#######################################
# Odoo Self-Hosted Setup Script
# For Ubuntu 22.04/24.04 (Proxmox LXC)
#######################################

echo "=========================================="
echo "Odoo Self-Hosted Setup Script"
echo "=========================================="

# Update system packages
echo "[1/6] Updating system packages..."
apt update && apt upgrade -y

# Install dependencies
echo "[2/6] Installing dependencies..."
apt install -y \
    ca-certificates \
    curl \
    gnupg \
    lsb-release \
    git \
    ufw \
    ifupdown \
    vim

# Network config for privileged LXC container in proxmox
IP="192.168.7.104"
GW="192.168.7.1"
DNS="192.168.7.69"
MASK="255.255.255.0"

cat >/etc/network/interfaces <<EOF
auto lo
iface lo inet loopback

auto eth0
iface eth0 inet static
    address ${IP}
    netmask ${MASK}
    gateway ${GW}
    dns-nameservers ${GW} ${DNS} 1.1.1.1
EOF

ifdown eth0 2>/dev/null || true
ifup eth0 || true

# Add Docker's official GPG key
echo "[3/6] Setting up Docker repository..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
chmod a+r /etc/apt/keyrings/docker.asc

# Add Docker repository
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
  $(. /etc/os-release && echo "$VERSION_CODENAME") stable" | tee /etc/apt/sources.list.d/docker.list >/dev/null

# Install Docker
echo "[4/6] Installing Docker..."
apt update
apt install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

# Start and enable Docker
systemctl start docker
systemctl enable docker

# Verify Docker installation
echo "[5/6] Verifying Docker installation..."
docker --version
docker compose version

# Create Odoo directory structure
echo "[6/6] Setting up Odoo deployment..."
ODOO_DIR="/opt/odoo"
mkdir -p ${ODOO_DIR}/{config,addons}

# Create docker-compose.yml
cat >${ODOO_DIR}/docker-compose.yml <<'EOF'
version: '3.8'

services:
  odoo:
    image: odoo:17.0
    container_name: odoo
    depends_on:
      db:
        condition: service_healthy
    ports:
      - "8069:8069"
      - "8072:8072"
    volumes:
      - odoo-web-data:/var/lib/odoo
      - ./config:/etc/odoo
      - ./addons:/mnt/extra-addons
    environment:
      - HOST=db
      - PORT=5432
      - USER=odoo
      - PASSWORD=${POSTGRES_PASSWORD:-odoo_secure_password}
    restart: unless-stopped

  db:
    image: postgres:15-alpine
    container_name: odoo-db
    environment:
      - POSTGRES_DB=postgres
      - POSTGRES_USER=odoo
      - POSTGRES_PASSWORD=${POSTGRES_PASSWORD:-odoo_secure_password}
      - PGDATA=/var/lib/postgresql/data/pgdata
    volumes:
      - odoo-db-data:/var/lib/postgresql/data/pgdata
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U odoo"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: unless-stopped

volumes:
  odoo-web-data:
  odoo-db-data:
EOF

# Create odoo.conf
cat >${ODOO_DIR}/config/odoo.conf <<'EOF'
[options]
db_host = db
db_port = 5432
db_user = odoo
db_password = odoo_secure_password

; Admin master password - CHANGE THIS IN PRODUCTION
admin_passwd = admin_master_password_change_me

; Addons paths
addons_path = /mnt/extra-addons

; Performance settings
workers = 2
max_cron_threads = 1
limit_memory_hard = 2684354560
limit_memory_soft = 2147483648
limit_time_cpu = 600
limit_time_real = 1200

; Logging
log_level = info

; HTTP settings
http_port = 8069
longpolling_port = 8072
proxy_mode = True

; Security - set to False after initial setup
list_db = True
EOF

# Create .env file
cat >${ODOO_DIR}/.env <<'EOF'
POSTGRES_PASSWORD=odoo_secure_password
EOF

# Set permissions
chmod 600 ${ODOO_DIR}/.env
chmod 644 ${ODOO_DIR}/config/odoo.conf

# Configure firewall
echo "Configuring firewall..."
ufw allow 22/tcp
ufw allow 8069/tcp
ufw allow 8072/tcp
ufw --force enable

# Pull Docker images
echo "Pulling Docker images (this may take a few minutes)..."
cd ${ODOO_DIR}
docker compose pull

echo ""
echo "=========================================="
echo "Setup Complete!"
echo "=========================================="
echo ""
echo "Odoo files installed to: ${ODOO_DIR}"
echo ""
echo "IMPORTANT: Before starting, update passwords:"
echo "  1. Edit ${ODOO_DIR}/.env"
echo "  2. Edit ${ODOO_DIR}/config/odoo.conf (admin_passwd and db_password)"
echo ""
echo "To start Odoo:"
echo "  cd ${ODOO_DIR}"
echo "  docker compose up -d"
echo ""
echo "To view logs:"
echo "  docker compose logs -f"
echo ""
echo "Access Odoo at: http://<your-server-ip>:8069"
echo ""
