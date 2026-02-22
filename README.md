# Odoo Self-Hosted Deployment

This setup deploys Odoo 17 (CRM/ATS/ERP) with PostgreSQL using Docker Compose.

## Quick Start

```bash
# Start Odoo and PostgreSQL containers
docker compose up -d

# View logs
docker compose logs -f
```

Access Odoo at **http://localhost:8069**

## First-Time Setup

1. Navigate to http://localhost:8069
2. Create a new database:
   - **Master Password**: `admin_master_password_change_me` (from `config/odoo.conf`)
   - **Database Name**: Choose a name (e.g., `mycompany`)
   - **Email**: Your admin email
   - **Password**: Your admin password
   - **Language/Country**: Select yours
3. Log in and go to **Apps**
4. Install **CRM** and **Recruitment** (ATS) modules

## Directory Structure

```
odoo/
├── docker-compose.yml    # Odoo + PostgreSQL containers
├── config/
│   └── odoo.conf         # Odoo configuration
├── addons/               # Custom addons directory
└── README.md
```

## Configuration

### Change Passwords (Required for Production)

1. Create a `.env` file:
```bash
cp .env.example .env
```

2. Edit `.env`:
```
POSTGRES_PASSWORD=your_secure_password_here
```

3. Update `config/odoo.conf`:
```
admin_passwd = your_secure_master_password
db_password = your_secure_password_here
```

### Key Config Options (odoo.conf)

| Option          | Description                                    |
|-----------------|------------------------------------------------|
| `admin_passwd`  | Master password for database management        |
| `workers`       | Number of worker processes (0 = single thread) |
| `list_db`       | Show database list on login (False for security) |
| `proxy_mode`    | Enable if behind reverse proxy                 |

## Production Setup

### 1. Reverse Proxy (Nginx)

```nginx
upstream odoo {
    server 127.0.0.1:8069;
}

upstream odoochat {
    server 127.0.0.1:8072;
}

server {
    listen 80;
    server_name odoo.yourdomain.com;

    proxy_read_timeout 720s;
    proxy_connect_timeout 720s;
    proxy_send_timeout 720s;

    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Real-IP $remote_addr;

    location /longpolling {
        proxy_pass http://odoochat;
    }

    location / {
        proxy_redirect off;
        proxy_pass http://odoo;
    }

    location ~* /web/static/ {
        proxy_cache_valid 200 90m;
        proxy_buffering on;
        expires 864000;
        proxy_pass http://odoo;
    }
}
```

### 2. SSL/TLS

Use Let's Encrypt with certbot for SSL termination.

### 3. Backups

```bash
# Backup PostgreSQL database
docker exec odoo-db pg_dump -U odoo your_database_name > backup_$(date +%Y%m%d).sql

# Backup filestore
docker cp odoo:/var/lib/odoo ./backup-filestore

# Restore database
cat backup.sql | docker exec -i odoo-db psql -U odoo your_database_name
```

### 4. Updates

```bash
docker compose pull
docker compose up -d
```

## Useful Commands

```bash
# Start
docker compose up -d

# Stop
docker compose down

# View logs
docker compose logs -f odoo
docker compose logs -f db

# Status
docker compose ps

# Enter Odoo shell
docker exec -it odoo bash

# Enter PostgreSQL shell
docker exec -it odoo-db psql -U odoo

# Restart Odoo only
docker compose restart odoo
```

## Troubleshooting

### View Logs
```bash
docker compose logs -f
```

### Database Won't Start
```bash
# Check if volume has issues
docker volume inspect odoo_odoo-db-data

# Nuclear option: remove volumes and start fresh
docker compose down -v
docker compose up -d
```

### Reset Admin Password
```bash
docker exec -it odoo-db psql -U odoo -d your_database_name
UPDATE res_users SET password='new_password' WHERE login='admin';
\q
```

## Ports

| Port | Service |
|------|---------|
| 8069 | Odoo Web Interface |
| 8072 | Odoo Longpolling (live chat) |
