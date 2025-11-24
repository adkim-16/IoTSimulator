# Deployment Guide

So you need to deploy this thing to production. We've been there. This guide walks through everything we learned the hard way, so hopefully you don't have to.

## What You're Deploying

This system has a few moving parts:
- **Phoenix app** - The web interface (LiveView, so it's real-time)
- **PostgreSQL** - Where we store simulations, users, device models, etc.
- **MQTT broker** - How the app talks to IoT simulators
- **IoT simulator** - Runs in separate containers when simulations start

Everything runs in Docker containers, which makes deployment way easier than it could be. We use Docker Compose to orchestrate it all.

## Who This Is For

If you're an IT person or sysadmin deploying this, this guide should have what you need. We tried to make it step-by-step with actual commands you can copy-paste. If something's missing or confusing, that's on us - feel free to update the doc as you figure things out.

---

## What You Need

### Server Specs

You don't need a beast of a machine, but here's what we'd recommend:
- **OS**: Linux (Ubuntu 20.04+ works great, but any Linux with Docker should be fine)
- **CPU**: At least 2 cores, more is better if you're running lots of simulations
- **RAM**: 4GB minimum, 8GB if you want some breathing room
- **Disk**: 10GB should be plenty, but depends on how much data you're storing
- **Network**: You'll need ports 80/443 for web traffic, 1883 for MQTT (if exposing it), and 5432 for PostgreSQL (keep this internal only)

### Software Requirements

You'll need Docker and Docker Compose. That's pretty much it.

**Docker Engine** (20.10+):
- Install from: https://docs.docker.com/engine/install/
- Check it worked: `docker --version`

**Docker Compose** (v2.0+):
- Usually comes with Docker Desktop, or install separately
- Check: `docker compose version`

**Git** (for getting the code):
- Most systems have this already
- Check: `git --version`

### Network Stuff

The server needs internet access to pull Docker images. You'll also want to configure your firewall:
- Open ports 80 and 443 for web traffic
- Port 1883 for MQTT (only if you need external devices to connect)
- Keep PostgreSQL (5432) locked down - only accessible from localhost or your internal network

---

## Getting Started

### Step 1: Get the Code

First, pick a spot for the application. We put it in `/opt` but you can put it wherever makes sense for your setup:

```bash
sudo mkdir -p /opt/mann-hummel-iot
cd /opt/mann-hummel-iot
```

Then either clone from git:
```bash
git clone <repository-url> .
cd 2025Fall-Team13-Mann-Hummel
```

Or if you have a release package:
```bash
tar -xzf mann-hummel-iot-release.tar.gz
cd 2025Fall-Team13-Mann-Hummel
```

### Step 2: Set Up Environment Variables

You'll need a `.env` file with your production settings. Create it in the project root:

```bash
# Database - use a STRONG password here
DATABASE_URL=ecto://postgres:CHANGE_ME_STRONG_PASSWORD@postgres:5432/my_app_prod

# Secret key - generate this (see below)
SECRET_KEY_BASE=GENERATE_A_SECURE_SECRET_HERE

# Server settings
PORT=4000
PHX_HOST=your-domain.com  # Change this to your actual domain

# MQTT broker (usually stays as-is if using Docker Compose)
MQTT_HOST=mqtt-broker
MQTT_PORT=1883

# Production mode
MIX_ENV=prod
PHX_SERVER=true

# Optional: adjust if you have lots of concurrent users
POOL_SIZE=10
```

**Generate the secret key** (don't skip this - the app won't start without it):
```bash
docker run --rm elixir:1.15-alpine sh -c "mix local.hex --force && mix phx.gen.secret"
```

Copy that long string it spits out and paste it as `SECRET_KEY_BASE` in your `.env` file. Also make sure to replace `CHANGE_ME_STRONG_PASSWORD` with an actual strong password - we've seen people forget this and it's not pretty.

### Step 3: Production Docker Compose File

You'll need a production version of the docker-compose file. Create `compose.prod.yml` in the project root:

```yaml
name: mh-device-simulator-prod

services:
  # MQTT Broker
  mqtt-broker:
    build:
      context: ./mqtt-broker
    container_name: mqtt-broker-prod
    restart: unless-stopped
    ports:
      - "1883:1883"
    volumes:
      - mosquitto_data:/mosquitto/data
      - mosquitto_logs:/mosquitto/log
    networks:
      - app-network

  # PostgreSQL Database
  postgres:
    image: postgres:14
    container_name: postgres-prod
    restart: unless-stopped
    environment:
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD:-CHANGE_ME_STRONG_PASSWORD}
      POSTGRES_DB: my_app_prod
    ports:
      - "127.0.0.1:5432:5432"  # Only accessible from localhost
    volumes:
      - pgdata:/var/lib/postgresql/data
    networks:
      - app-network
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      timeout: 5s
      retries: 5

  # Phoenix Application
  phoenix-app:
    build:
      context: ./app
      dockerfile: Dockerfile
    container_name: phoenix-app-prod
    restart: unless-stopped
    depends_on:
      postgres:
        condition: service_healthy
      mqtt-broker:
        condition: service_started
    environment:
      DATABASE_URL: ${DATABASE_URL}
      SECRET_KEY_BASE: ${SECRET_KEY_BASE}
      PORT: ${PORT:-4000}
      MQTT_HOST: ${MQTT_HOST:-mqtt-broker}
      MQTT_PORT: ${MQTT_PORT:-1883}
      MIX_ENV: ${MIX_ENV:-prod}
      PHX_SERVER: ${PHX_SERVER:-true}
      PHX_HOST: ${PHX_HOST}
      POOL_SIZE: ${POOL_SIZE:-10}
    ports:
      - "${PORT:-4000}:4000"
    volumes:
      - /var/run/docker.sock:/var/run/docker.sock
    networks:
      - app-network
    healthcheck:
      test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost:4000/health"]
      interval: 30s
      timeout: 10s
      retries: 3

  # Build-only target for IoT Simulation image
  simulation-builder:
    build:
      context: ./iot_simulator
    image: iot-simulation:prod
    profiles:
      - build-only

volumes:
  mosquitto_data:
  mosquitto_logs:
  pgdata:

networks:
  app-network:
    driver: bridge
```

---

## Building and Installing

### Build the Images

First, build all the Docker images. This compiles the Elixir code, sets up the MQTT broker, and pulls the PostgreSQL image:

```bash
docker compose -f compose.prod.yml build --no-cache
```

This will take a few minutes (5-15 depending on your connection and CPU). The `--no-cache` flag makes sure you get a fresh build, which is good for production. You'll see it compiling dependencies, building assets, etc.

If everything worked, you should see "Successfully built" messages with no errors.

### Start the Database and MQTT Broker

Start these two first - the app needs them to be ready before it can start:

```bash
docker compose -f compose.prod.yml up -d postgres mqtt-broker
```

Give it 30-60 seconds to initialize, then check they're running:

```bash
docker compose -f compose.prod.yml ps
```

You should see both showing as "running" or "healthy". If postgres shows "healthy", you're good to go. If it's still starting, wait a bit longer.

### Set Up the Database

Now run the migrations to create all the tables:

```bash
docker compose -f compose.prod.yml run --rm phoenix-app mix ecto.migrate
```

You should see something like "X migrations applied". If you see errors, check the troubleshooting section.

Then seed the database with initial data (creates the admin user and some device models):

```bash
docker compose -f compose.prod.yml run --rm phoenix-app mix run priv/repo/seeds.exs
```

This creates an admin user with username `admin` and password `123`. **Change this immediately after you log in** - we're serious about this one.

### Start the Application

Now start the Phoenix app:

```bash
docker compose -f compose.prod.yml up -d phoenix-app
```

Check the logs to make sure it started okay:

```bash
docker compose -f compose.prod.yml logs -f phoenix-app
```

You should see "Starting Phoenix server..." and "Access AppWeb.Endpoint at http://0.0.0.0:4000". If you see errors, scroll down to the troubleshooting section.

### Quick Verification

Make sure everything is running:

```bash
docker compose -f compose.prod.yml ps
```

All three services (postgres, mqtt-broker, phoenix-app) should show as "running" or "healthy". If something's not running, check the logs for that service.

### Or Use the Automated Script

If you want to automate all of this (and who doesn't?), here's a script that does everything:

```bash
#!/bin/bash
set -e

echo "=== Mann-Hummel IoT Simulator Deployment ==="
echo ""

# Check prerequisites
echo "Checking prerequisites..."
command -v docker >/dev/null 2>&1 || { echo "Docker is required but not installed. Aborting." >&2; exit 1; }
command -v docker compose >/dev/null 2>&1 || { echo "Docker Compose is required but not installed. Aborting." >&2; exit 1; }

# Check for .env file
if [ ! -f .env ]; then
    echo "ERROR: .env file not found. Please create it with production configuration."
    exit 1
fi

# Build images
echo "Building Docker images..."
docker compose -f compose.prod.yml build --no-cache

# Start infrastructure services
echo "Starting database and MQTT broker..."
docker compose -f compose.prod.yml up -d postgres mqtt-broker

# Wait for database to be ready
echo "Waiting for database to be ready..."
sleep 10

# Run migrations
echo "Running database migrations..."
docker compose -f compose.prod.yml run --rm phoenix-app mix ecto.migrate

# Seed database
echo "Seeding database..."
docker compose -f compose.prod.yml run --rm phoenix-app mix run priv/repo/seeds.exs

# Start application
echo "Starting Phoenix application..."
docker compose -f compose.prod.yml up -d phoenix-app

# Final verification
echo ""
echo "=== Deployment Complete ==="
echo "Checking service status..."
docker compose -f compose.prod.yml ps

echo ""
echo "Application should be available at: http://localhost:4000"
echo "Default admin credentials: admin / 123"
echo "IMPORTANT: Change default password after first login!"
```

Make it executable:
```bash
chmod +x deploy.sh
```

Run the deployment:
```bash
./deploy.sh
```

---

## Configuration Details

### Database Settings

The database connection string is in your `.env` file. It looks like this:

```
DATABASE_URL=ecto://postgres:MySecurePassword123@postgres:5432/my_app_prod
```

The format is: `ecto://USERNAME:PASSWORD@HOST:PORT/DATABASE`

- **USERNAME**: Usually `postgres`
- **PASSWORD**: Whatever you set in `POSTGRES_PASSWORD` in the compose file
- **HOST**: Use `postgres` (the service name in Docker Compose)
- **PORT**: `5432` (standard PostgreSQL port)
- **DATABASE**: `my_app_prod` (or whatever you named it)

**Changing the database password**:
1. Update `POSTGRES_PASSWORD` in `compose.prod.yml`
2. Update the password in `DATABASE_URL` in `.env` (they need to match)
3. Restart: `docker compose -f compose.prod.yml restart postgres phoenix-app`

### Application Configuration

Most of the config comes from your `.env` file. The app reads from:
- `app/config/runtime.exs` - Reads environment variables at runtime
- `app/config/prod.exs` - Production-specific settings (usually doesn't need changes)
- `.env` - Your actual config (don't commit this to git)

**Must-have environment variables**:
- `DATABASE_URL` - PostgreSQL connection string
- `SECRET_KEY_BASE` - Secret for signing cookies (generate this, don't make one up)
- `PHX_HOST` - Your domain name (for generating URLs)
- `PORT` - HTTP port (default 4000)
- `MQTT_HOST` - MQTT broker hostname (usually `mqtt-broker` in Docker)
- `MQTT_PORT` - MQTT port (usually 1883)

**Optional but useful**:
- `POOL_SIZE` - Database connection pool (default 10, increase if you have lots of users)
- `PHX_SERVER` - Set to `true` for production (enables the web server)

### MQTT Broker Configuration

MQTT broker configuration is in `mqtt-broker/mosquitto.conf`:

```conf
listener 1883
allow_anonymous true
log_dest stdout
```

**For Production Security** (see Security Configuration section):
- Disable anonymous access
- Configure authentication
- Enable TLS/SSL

---

## Database Setup

### Initial Database Creation

The database is automatically created by PostgreSQL when the container starts if it doesn't exist. The database name is specified in the `POSTGRES_DB` environment variable.

### Running Migrations

Database migrations are automatically run by the `entrypoint.sh` script when the Phoenix application starts. However, you can also run them manually:

```bash
# Run all pending migrations
docker compose -f compose.prod.yml exec phoenix-app mix ecto.migrate

# Check migration status
docker compose -f compose.prod.yml exec phoenix-app mix ecto.migrations

# Rollback last migration (if needed)
docker compose -f compose.prod.yml exec phoenix-app mix ecto.rollback
```

### Database Backup

**Create Backup**:
```bash
# Backup database
docker compose -f compose.prod.yml exec postgres pg_dump -U postgres my_app_prod > backup_$(date +%Y%m%d_%H%M%S).sql

# Or using Docker directly
docker exec postgres-prod pg_dump -U postgres my_app_prod > backup_$(date +%Y%m%d_%H%M%S).sql
```

**Restore Backup**:
```bash
# Restore from backup
docker compose -f compose.prod.yml exec -T postgres psql -U postgres my_app_prod < backup_20250101_120000.sql
```

### Database Maintenance

**Access PostgreSQL Console**:
```bash
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod
```

**Common Database Operations**:
```sql
-- List all tables
\dt

-- View users
SELECT id, email, inserted_at FROM users;

-- View simulations
SELECT id, name, created_by, inserted_at FROM simulations;

-- Check database size
SELECT pg_size_pretty(pg_database_size('my_app_prod'));
```

---

## Security Configuration

### 1. Enable HTTPS

**Using Reverse Proxy (Recommended)**:

Set up Nginx or another reverse proxy in front of the application:

```nginx
# /etc/nginx/sites-available/mann-hummel-iot
server {
    listen 80;
    server_name your-domain.com;
    return 301 https://$server_name$request_uri;
}

server {
    listen 443 ssl http2;
    server_name your-domain.com;

    ssl_certificate /etc/letsencrypt/live/your-domain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/your-domain.com/privkey.pem;
    ssl_protocols TLSv1.2 TLSv1.3;
    ssl_ciphers HIGH:!aNULL:!MD5;

    location / {
        proxy_pass http://localhost:4000;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
```

**Obtain SSL Certificate** (Let's Encrypt):
```bash
sudo apt-get install certbot python3-certbot-nginx
sudo certbot --nginx -d your-domain.com
```

**Configure Phoenix for HTTPS** (if not using reverse proxy):

Update `app/config/runtime.exs` to enable HTTPS:

```elixir
config :app_backend, AppWeb.Endpoint,
  url: [host: host, port: 443, scheme: "https"],
  https: [
    port: 443,
    cipher_suite: :strong,
    keyfile: System.get_env("SSL_KEY_PATH"),
    certfile: System.get_env("SSL_CERT_PATH")
  ],
  force_ssl: [hsts: true]
```

### 2. Secure Database Access

**Restrict PostgreSQL Port**:
- In `compose.prod.yml`, bind PostgreSQL to localhost only:
  ```yaml
  ports:
    - "127.0.0.1:5432:5432"
  ```

**Use Strong Passwords**:
- Generate strong passwords for database users
- Store passwords securely (use secrets management)

### 3. Secure MQTT Broker

**Enable Authentication**:

1. Create password file:
```bash
docker compose -f compose.prod.yml exec mqtt-broker mosquitto_passwd -c /mosquitto/config/passwords mqtt_user
```

2. Update `mqtt-broker/mosquitto.conf`:
```conf
listener 1883
allow_anonymous false
password_file /mosquitto/config/passwords
log_dest stdout
```

3. Update application to use credentials:
```elixir
# In app/lib/app_backend/mqtt/publisher.ex and subscriber.ex
# Add username and password to Tortoise connection
```

**Enable TLS/SSL for MQTT** (recommended for production):
```conf
listener 8883
cafile /mosquitto/config/ca.crt
certfile /mosquitto/config/server.crt
keyfile /mosquitto/config/server.key
require_certificate false
```

### 4. Application Security

**Change Default Admin Password**:
- Immediately after deployment, log in and change the default admin password
- Use strong, unique passwords

**Set Secure SECRET_KEY_BASE**:
- Generate a new secret key: `mix phx.gen.secret`
- Store it securely (environment variable, secrets manager)

**Configure CORS** (if needed):
```elixir
# In app/config/prod.exs
config :app_backend, AppWeb.Endpoint,
  check_origin: ["https://your-domain.com"]
```

**Enable Rate Limiting** (consider adding):
- Use a library like `hammer` or `ex_rated` for rate limiting
- Protect authentication endpoints

### 5. Firewall Configuration

**Recommended Firewall Rules**:
```bash
# Allow HTTP/HTTPS
sudo ufw allow 80/tcp
sudo ufw allow 443/tcp

# Allow MQTT (if exposed externally)
sudo ufw allow 1883/tcp

# Deny direct PostgreSQL access from internet
# (only allow from localhost or internal network)
```

### 6. Container Security

**Run Containers as Non-Root** (if possible):
- Update Dockerfiles to use non-root users
- Set appropriate file permissions

**Keep Images Updated**:
- Regularly update base images
- Scan images for vulnerabilities: `docker scan <image-name>`

**Limit Resource Usage**:
```yaml
# In compose.prod.yml
services:
  phoenix-app:
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '1'
          memory: 1G
```

---

## Verification Plan

### 1. Service Health Checks

**Check All Services Are Running**:
```bash
docker compose -f compose.prod.yml ps
```

**Expected Output**: All services show "running" or "healthy" status.

**Check Service Logs**:
```bash
# All services
docker compose -f compose.prod.yml logs --tail=50

# Individual services
docker compose -f compose.prod.yml logs phoenix-app
docker compose -f compose.prod.yml logs postgres
docker compose -f compose.prod.yml logs mqtt-broker
```

**Expected Output**: No error messages, services started successfully.

### 2. Database Verification

**Verify Database Connection**:
```bash
docker compose -f compose.prod.yml exec phoenix-app mix ecto.migrations
```

**Expected Output**: Shows migration status, all migrations applied.

**Verify Database Content**:
```bash
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "SELECT COUNT(*) FROM users;"
```

**Expected Output**: Returns count of users (should be at least 1 for admin user).

### 3. Web Application Verification

**Test HTTP Endpoint**:
```bash
# Check if application responds
curl -I http://localhost:4000

# Expected: HTTP/1.1 200 OK or 302 Found (redirect)
```

**Test Login Page**:
```bash
curl http://localhost:4000/login

# Expected: HTML content with login form
```

**Test Application Access**:
1. Open browser: `http://your-domain.com` or `http://localhost:4000`
2. Navigate to login page
3. Login with default credentials: `admin` / `123`
4. Verify redirect to simulations page
5. Verify no errors in browser console (F12)

**Test API Endpoints** (if applicable):
```bash
# Health check endpoint (if implemented)
curl http://localhost:4000/health

# Expected: {"status": "ok"} or similar
```

### 4. MQTT Verification

**Test MQTT Connection**:
```bash
# Subscribe to test topic
docker compose -f compose.prod.yml exec mqtt-broker mosquitto_sub -h localhost -t "test/topic" -v

# In another terminal, publish a message
docker compose -f compose.prod.yml exec mqtt-broker mosquitto_pub -h localhost -t "test/topic" -m "test message"
```

**Expected Output**: Subscriber receives the test message.

**Verify MQTT Integration**:
1. Log into the web application
2. Create a new simulation
3. Start the simulation
4. Verify devices appear in the device control page
5. Verify real-time updates are working

### 5. Functional Verification

**Create and Manage Simulations**:
1. Log in to the application
2. Create a new simulation with device counts
3. Verify simulation appears in the list
4. Start the simulation
5. Verify redirect to device control page
6. Verify real-time device data is displayed
7. Stop the simulation
8. Verify simulation status updates

**Device Management**:
1. Start a simulation
2. Add devices using the "Add Devices" action
3. Verify device count updates in real-time
4. Remove selected devices
5. Verify device count decreases

**Performance Monitoring**:
1. Navigate to performance dashboard (if available)
2. Verify CPU and RAM metrics are displayed
3. Verify charts update in real-time

### 6. Load Testing (Optional)

**Basic Load Test**:
```bash
# Install Apache Bench (if not installed)
sudo apt-get install apache2-utils

# Run load test
ab -n 1000 -c 10 http://localhost:4000/

# Expected: All requests complete successfully
```

### 7. Security Verification

**Verify HTTPS** (if configured):
```bash
curl -I https://your-domain.com

# Expected: HTTP/2 200 or 302, no SSL errors
```

**Verify Database Security**:
```bash
# Try to connect from external host (should fail if properly configured)
# From another machine:
psql -h your-server-ip -U postgres -d my_app_prod

# Expected: Connection refused or timeout
```

**Verify Default Password Changed**:
- Attempt to login with default credentials after changing password
- Expected: Login should fail

### Verification Checklist

- [ ] All Docker containers are running
- [ ] Database migrations completed successfully
- [ ] Database contains initial seed data
- [ ] Web application is accessible
- [ ] Login page loads correctly
- [ ] Can log in with admin credentials
- [ ] Can create a simulation
- [ ] Can start a simulation
- [ ] Device telemetry displays in real-time
- [ ] MQTT broker is accessible
- [ ] MQTT messages are being published/subscribed
- [ ] HTTPS is enabled (if configured)
- [ ] Default admin password has been changed
- [ ] Database is not accessible from external network
- [ ] Application logs show no errors
- [ ] Performance metrics are being collected

---

## When Things Go Wrong

We've hit all of these issues. Here's what we learned:

### Build Problems

**"Cannot connect to Docker daemon"**

Docker isn't running. Check if it's started:

```bash
sudo systemctl status docker
```

If it's not running, start it:
```bash
sudo systemctl start docker
```

If you get permission errors, you might need to add your user to the docker group:
```bash
sudo usermod -aG docker $USER
```
Then log out and back in (or restart your session).

**Build fails with dependency errors**

Usually means the build can't reach the internet or Hex (the Elixir package manager). Check your connection:

```bash
ping hex.pm
```

If that works, try clearing the Docker cache and rebuilding:
```bash
docker compose -f compose.prod.yml build --no-cache
```

**"No space left on device"**

Docker images take up space. Check how much you have:

```bash
df -h
```

Clean up old Docker stuff:
```bash
docker system prune -a
docker volume prune
```

This removes unused images and volumes. Be careful - it removes everything you're not using.

### Installation Problems

**Database migrations fail**

This usually means the database isn't ready or the connection string is wrong. Check the database is actually running:

```bash
docker compose -f compose.prod.yml exec postgres psql -U postgres -c "SELECT version();"
```

If that works, check your `DATABASE_URL` in `.env`:
```bash
cat .env | grep DATABASE_URL
```

Make sure the password matches what's in `compose.prod.yml`. If migrations are really messed up, you can reset (WARNING: this deletes all data):

```bash
docker compose -f compose.prod.yml down -v
docker compose -f compose.prod.yml up -d postgres
sleep 10
docker compose -f compose.prod.yml run --rm phoenix-app mix ecto.create
docker compose -f compose.prod.yml run --rm phoenix-app mix ecto.migrate
```

**App won't start / container exits immediately**

Check the logs first - they'll tell you what's wrong:

```bash
docker compose -f compose.prod.yml logs phoenix-app
```

Common issues:
- Missing `SECRET_KEY_BASE` - check your `.env` file has it set
- Wrong `DATABASE_URL` - the app can't connect to the database
- Missing environment variables

To check what the container sees:
```bash
docker compose -f compose.prod.yml exec phoenix-app env | grep -E "DATABASE_URL|SECRET_KEY_BASE"
```

If `SECRET_KEY_BASE` is missing, generate it and add it to `.env`, then restart.

**Port 4000 already in use**

Something else is using that port. Find what it is:

```bash
sudo lsof -i :4000
# Or on Linux:
sudo netstat -tulpn | grep :4000
```

Either kill that process or change the port in your `.env`:
```
PORT=4001
```

Then restart everything.

### Runtime Issues

**Database connection errors**

If you see "password authentication failed" or connection timeouts, the app can't talk to the database. Check:

1. Is the database running?
```bash
docker compose -f compose.prod.yml ps postgres
```

2. Does the password in `DATABASE_URL` match `POSTGRES_PASSWORD` in the compose file? They need to be identical.

3. Test the connection string the app sees:
```bash
docker compose -f compose.prod.yml exec phoenix-app sh -c "echo \$DATABASE_URL"
```

If the password is wrong, fix it in `.env` and restart both services.

**MQTT connection errors**

If the app can't connect to MQTT, check:

1. Is the broker running?
```bash
docker compose -f compose.prod.yml ps mqtt-broker
```

2. Check the broker logs for errors:
```bash
docker compose -f compose.prod.yml logs mqtt-broker
```

3. Test MQTT manually:
```bash
docker compose -f compose.prod.yml exec mqtt-broker mosquitto_pub -h localhost -t "test" -m "test"
```

Make sure `MQTT_HOST=mqtt-broker` and `MQTT_PORT=1883` in your `.env`. If it's still not working, restart the broker.

**CSS/JS files return 404 (page looks broken)**

Assets didn't build properly. Rebuild them:

```bash
docker compose -f compose.prod.yml exec phoenix-app mix assets.deploy
docker compose -f compose.prod.yml restart phoenix-app
```

**LiveView real-time updates not working**

This is usually a WebSocket issue. Check:

1. Browser console (F12) - look for WebSocket errors
2. Make sure `PHX_HOST` in `.env` matches the domain users are accessing (not localhost if they're using a domain)
3. If you're using a reverse proxy (Nginx), make sure it's configured for WebSocket upgrades:
   ```
   proxy_set_header Upgrade $http_upgrade;
   proxy_set_header Connection "upgrade";
   ```

Check the app logs for WebSocket errors:
```bash
docker compose -f compose.prod.yml logs phoenix-app | grep -i websocket
```

### Performance Issues

#### Issue: High CPU Usage

**Symptoms**: Application is slow, high CPU usage

**Solution**:
```bash
# Check container resource usage
docker stats

# Check for too many running simulations
# Limit concurrent simulations if needed

# Review application logs for errors
docker compose -f compose.prod.yml logs phoenix-app | grep -i error

# Consider increasing resources or optimizing code
```

#### Issue: High Memory Usage

**Symptoms**: Out of memory errors, application crashes

**Solution**:
```bash
# Check memory usage
docker stats

# Review database connection pool size
# Reduce POOL_SIZE in .env if too high

# Check for memory leaks in application code
# Review logs for memory-related errors
```

#### Issue: Slow Database Queries

**Symptoms**: Application is slow, database queries take long time

**Solution**:
```bash
# Check database performance
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "SELECT * FROM pg_stat_activity;"

# Check for missing indexes
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "\d+ simulations"

# Analyze slow queries
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "SELECT * FROM pg_stat_statements ORDER BY total_time DESC LIMIT 10;"
```

### Getting Help

**Collect Diagnostic Information**:
```bash
# Create diagnostic script
cat > collect_diagnostics.sh << 'EOF'
#!/bin/bash
echo "=== System Information ==="
uname -a
docker --version
docker compose version

echo ""
echo "=== Container Status ==="
docker compose -f compose.prod.yml ps

echo ""
echo "=== Recent Logs ==="
docker compose -f compose.prod.yml logs --tail=50

echo ""
echo "=== Environment Variables ==="
docker compose -f compose.prod.yml exec phoenix-app env | grep -E "DATABASE_URL|SECRET_KEY_BASE|MQTT|PHX"

echo ""
echo "=== Disk Space ==="
df -h

echo ""
echo "=== Memory Usage ==="
free -h
EOF

chmod +x collect_diagnostics.sh
./collect_diagnostics.sh > diagnostics.txt
```

**Review Logs**:
```bash
# Application logs
docker compose -f compose.prod.yml logs phoenix-app --tail=100

# Database logs
docker compose -f compose.prod.yml logs postgres --tail=100

# MQTT logs
docker compose -f compose.prod.yml logs mqtt-broker --tail=100
```

---

## Post-Deployment Tasks

### 1. Change Default Admin Password

**Immediately after deployment**:

1. Log in to the application: `http://your-domain.com`
2. Use default credentials: `admin` / `123`
3. Navigate to user settings (if available) or use database:
   ```bash
   docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod
   ```
   ```sql
   -- Update admin password (use a password hashing function)
   -- Or use the application's password change feature if available
   ```

### 2. Configure Monitoring

**Set Up Log Aggregation** (optional):
- Configure log forwarding to a centralized logging system
- Set up log rotation to prevent disk space issues

**Set Up Health Checks**:
- Configure monitoring system to check application health
- Set up alerts for service failures

### 3. Configure Backups

**Database Backup Schedule**:
```bash
# Create backup script
cat > /opt/mann-hummel-iot/backup.sh << 'EOF'
#!/bin/bash
BACKUP_DIR="/opt/mann-hummel-iot/backups"
mkdir -p $BACKUP_DIR
DATE=$(date +%Y%m%d_%H%M%S)
docker exec postgres-prod pg_dump -U postgres my_app_prod | gzip > $BACKUP_DIR/db_backup_$DATE.sql.gz
# Keep only last 30 days of backups
find $BACKUP_DIR -name "db_backup_*.sql.gz" -mtime +30 -delete
EOF

chmod +x /opt/mann-hummel-iot/backup.sh

# Add to crontab (daily at 2 AM)
crontab -e
# Add: 0 2 * * * /opt/mann-hummel-iot/backup.sh
```

### 4. Set Up SSL Certificate Renewal

**If using Let's Encrypt**:
```bash
# Certbot auto-renewal is usually set up automatically
# Verify renewal:
sudo certbot renew --dry-run
```

### 5. Document Deployment

**Record Deployment Information**:
- Deployment date and time
- Version/release tag deployed
- Configuration changes made
- Any customizations applied

---

## Maintenance and Updates

### Updating the Application

**Pull Latest Changes**:
```bash
cd /opt/mann-hummel-iot/2025Fall-Team13-Mann-Hummel
git pull origin main  # or appropriate branch
```

**Rebuild and Deploy**:
```bash
# Backup database first
./backup.sh

# Rebuild images
docker compose -f compose.prod.yml build

# Run new migrations (if any)
docker compose -f compose.prod.yml run --rm phoenix-app mix ecto.migrate

# Restart services
docker compose -f compose.prod.yml up -d
```

### Database Maintenance

**Regular Maintenance Tasks**:
```bash
# Vacuum database (weekly)
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "VACUUM ANALYZE;"

# Check database size
docker compose -f compose.prod.yml exec postgres psql -U postgres -d my_app_prod -c "SELECT pg_size_pretty(pg_database_size('my_app_prod'));"
```

### Monitoring and Alerts

**Set Up Monitoring** (recommended tools):
- **Prometheus + Grafana**: For metrics and dashboards
- **ELK Stack**: For log aggregation
- **Uptime Monitoring**: External service to check application availability

**Key Metrics to Monitor**:
- Application response time
- Database connection pool usage
- MQTT message throughput
- Container resource usage (CPU, memory)
- Disk space usage
- Error rates in logs

### Rollback Procedure

**If Deployment Fails**:
```bash
# Stop current deployment
docker compose -f compose.prod.yml down

# Restore previous version
git checkout <previous-version-tag>

# Restore database backup (if needed)
gunzip < backup_YYYYMMDD_HHMMSS.sql.gz | docker compose -f compose.prod.yml exec -T postgres psql -U postgres my_app_prod

# Restart services
docker compose -f compose.prod.yml up -d
```

---

## Appendix

### A. Environment Variable Reference

| Variable | Required | Default | Description |
|----------|----------|---------|-------------|
| `DATABASE_URL` | Yes | - | PostgreSQL connection string |
| `SECRET_KEY_BASE` | Yes | - | Secret key for signing |
| `PHX_HOST` | Yes | - | Public hostname |
| `PORT` | No | 4000 | HTTP server port |
| `MQTT_HOST` | No | mqtt-broker | MQTT broker hostname |
| `MQTT_PORT` | No | 1883 | MQTT broker port |
| `MIX_ENV` | No | prod | Elixir environment |
| `PHX_SERVER` | No | true | Enable Phoenix server |
| `POOL_SIZE` | No | 10 | Database connection pool size |
| `POSTGRES_PASSWORD` | Yes | - | PostgreSQL password |

### B. Port Reference

| Port | Service | Access |
|------|---------|--------|
| 4000 | Phoenix Application | Public (or via reverse proxy) |
| 5432 | PostgreSQL | Internal only (localhost) |
| 1883 | MQTT Broker | Internal (or public if needed) |

### C. File Locations

| File/Directory | Location | Purpose |
|----------------|----------|---------|
| Application Code | `/opt/mann-hummel-iot/2025Fall-Team13-Mann-Hummel/` | Main application |
| Environment Variables | `/opt/mann-hummel-iot/2025Fall-Team13-Mann-Hummel/.env` | Configuration |
| Database Data | Docker volume `pgdata` | PostgreSQL data |
| MQTT Data | Docker volume `mosquitto_data` | MQTT broker data |
| Logs | Docker container logs | Application logs |

### D. Useful Commands Reference

```bash
# Start all services
docker compose -f compose.prod.yml up -d

# Stop all services
docker compose -f compose.prod.yml down

# View logs
docker compose -f compose.prod.yml logs -f

# Restart a service
docker compose -f compose.prod.yml restart phoenix-app

# Execute command in container
docker compose -f compose.prod.yml exec phoenix-app <command>

# View container resource usage
docker stats

# Clean up unused resources
docker system prune -a
```

---

## Final Thoughts

That should cover most of what you need to get this deployed. We tried to include the stuff that tripped us up, but every environment is different. If you run into something we didn't cover, check the logs first - they usually tell you what's wrong.

A few things to remember:
- **Change the default admin password** 
- **Set up backups** 
- **Monitor the logs** -
- **Keep Docker images updated** 

Good luck with the deployment. If you find better ways to do things, update this doc so the next person has it easier.
