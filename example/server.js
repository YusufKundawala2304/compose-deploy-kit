// A tiny app that counts visits. Replace this folder with your own app.
const http = require("node:http");
const { Pool } = require("pg");

const db = new Pool(); // reads the PG* variables

async function main() {
  await db.query("create table if not exists visits (id serial primary key, at timestamptz not null default now())");

  http
    .createServer(async (req, res) => {
      try {
        if (req.url === "/health") {
          await db.query("select 1");
          res.end("ok");
          return;
        }
        await db.query("insert into visits default values");
        const { rows } = await db.query("select count(*)::int as n from visits");
        res.end(`Visits: ${rows[0].n}\n`);
      } catch (error) {
        console.error(error);
        res.statusCode = 503;
        res.end("not ready");
      }
    })
    .listen(3000);
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
