# Hosting

An Ubuntu server (Oracle Cloud Always Free) runs the API and Caddy, which gets
and renews the HTTPS certificate. The data is in MongoDB Atlas.

1. Open ports 80 and 443 in the cloud network's security list, and point the
   domain at the server's public IP.
2. Allow that IP in Atlas under Network Access.
3. On the server:
   ```bash
   sudo git clone https://github.com/YashvardhanPawar20/TrakFin /opt/trakfin
   sudo bash /opt/trakfin/deploy/server-setup.sh
   ```
4. Put these in `/etc/trakfin/` (never in git):
   - `server.env`: same as `backend/.env`, without `FIREBASE_CREDENTIALS`
   - `firebase_key.json`, readable by the container (`chmod 644`; the folder itself is root-only)
   - `deploy.env`: `DOMAIN=your-name.duckdns.org`
5. `sudo /opt/trakfin/deploy/deploy.sh` starts it, and later updates it, from `production`,
   so merge `master` into `production` first.

**Backups** run nightly into `/var/backups/trakfin` and the last 14 are kept. To
put one back (only adds what is missing):

```bash
sudo cat FILE | sudo docker exec -i trakfin-api-1 python -m scripts.backup restore
```

**Logs:** `sudo docker logs trakfin-api-1`
