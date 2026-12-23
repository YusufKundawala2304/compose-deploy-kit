# compose-deploy-kit

[![test](https://github.com/YusufKundawala2304/compose-deploy-kit/actions/workflows/test.yml/badge.svg)](https://github.com/YusufKundawala2304/compose-deploy-kit/actions/workflows/test.yml)

Safe, one command deploys for a Docker Compose app on your own server. Four small shell scripts, no extra services.

```sh
sh deploy/deploy.sh
```

1. **Back up** the database and uploaded files.
2. **Pull** the latest code.
3. **Rebuild** the app image and restart it.
4. **Check** that the app answers. If it does not, start the previous version again.

## Why

A small company rarely needs Kubernetes. It does need a backup before every change, a clear answer to "did it work?" and a way back. I host [two business platforms](https://github.com/YusufKundawala2304/business-platform-case-study) with scripts like these, and this is a general version of them.

## Try it

You need Docker with Compose, Git, curl and a Linux server or laptop. Fork this repo first, because the deploy pulls from it.

```sh
git clone https://github.com/<you>/compose-deploy-kit.git company-one
cd company-one
cp .env.example .env && chmod 600 .env    # then set POSTGRES_PASSWORD
sh deploy/deploy.sh
curl http://127.0.0.1:3000
```

The `example` folder is a tiny app that counts visits. Replace it with your own. Your app needs a health address that returns 200 only when it is ready, and it should keep uploads in `/app/uploads`.

## Several companies on one server

Clone the repo once per company, and give each `.env` its own `COMPOSE_PROJECT_NAME`, `APP_PORT` and password. Containers, databases and files stay separate. `Caddyfile.example` shows how to give each one its own web address with HTTPS.

## The scripts

| Script | What it does |
| :-- | :-- |
| `deploy/deploy.sh` | Back up, pull, rebuild, check, and roll back if the check fails |
| `deploy/backup.sh` | Database and uploads, with old copies removed after `KEEP_DAYS` |
| `deploy/restore-test.sh` | Restores the newest backup into a throwaway database to prove it works |
| `test.sh` | Runs the whole cycle with real containers, including a broken release |

## Good to know

1. **Database changes are not rolled back.** Only the app goes back. Keep each migration compatible with the previous version, or restore the backup by hand.
2. **Backups stay on the same server.** Copy them somewhere else as well.
3. **There is a short restart** while the new container starts.

## License

MIT
