# النسخ الاحتياطي
خدمة `backup` تحفظ نسخة يومية في `server/backups` وتبقي آخر 7. انسخ الفولدر لمكان خارج السيرفر.

## الاسترجاع (يمسح البيانات الحالية)
```
docker compose stop api
docker compose exec backup sh -c 'pg_restore -h db -U postgres --clean --if-exists -d glowpond /backups/db-DATE.dump'
docker compose run --rm -v ./backups:/b api sh -c 'tar -xzf /b/files-DATE.tar.gz -C /app/uploads'
docker compose start api
```
