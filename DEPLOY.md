# 部署手册（DEPLOY）

面向对象：**没有参与开发、但需要在全新环境把这套系统跑起来的人**。
按本文顺序执行即可复现，命令均经过实际验证（验证记录见文末）。

---

## 1. 环境前提

| 组件 | 版本要求 | 说明 |
| --- | --- | --- |
| JDK | 8 或 11 | 实测 `1.8.0_504`（Eclipse Temurin） |
| Maven | 3.8+ | 实测 `3.9.14` |
| Tomcat | **9.0.x** | **必须 9.x**。Tomcat 10/11 使用 `jakarta.servlet`，本项目为 `javax.servlet`，部署后会出现 404 或 `ClassNotFoundException: javax.servlet.*` |
| MySQL | 8.0（脚本兼容 5.7 / 9.0） | 字符集 `utf8mb4` |
| 端口 | 8080（应用） | 80 端口可选，见第 6 节 |

> 若本机只装了 Tomcat 10/11，不要试图修改项目去适配：那会把 `javax.*` 改成 `jakarta.*`，违反课程技术基线。请改用 Tomcat 9 或第 4 节的容器方式。

## 2. 获取代码与构建

```bash
git clone <仓库地址>
cd campus-book-trade

mvn -v                 # 确认 Java version 为 1.8.x / 11.x
mvn clean package -DskipTests
```

成功标志：

```
[INFO] Building war: ...\target\campus-book-trade.war
[INFO] BUILD SUCCESS
```

产物：`target/campus-book-trade.war`，上下文路径由文件名决定，即 `/campus-book-trade`。

## 3. 初始化数据库

```bash
# 建库、建表、写入测试账号（脚本第一行会 DROP DATABASE，重复执行是幂等的）
mysql -uroot -p < sql/campus_book_trade.sql

# 可选：导入样例教材，页面截图为空时建议执行
mysql -uroot -p < sql/add_sample_books.sql
```

验证：

```sql
USE campus_book_trade;
SHOW TABLES;                    -- 应有 user / book / orders / comment
SELECT username, role FROM `user`;   -- admin / student1 / student2
```

测试账号密码均为 `123456`（数据库存的是 MD5）。

## 4. 方式 A：Docker Compose 一键启动（推荐）

前提：已安装 Docker Desktop / Docker Engine + Compose v2。

```bash
# 1) 先完成第 2 步的 mvn package（镜像只复制 WAR，不在容器内构建）
mvn clean package -DskipTests

# 2) 启动 MySQL 8 + 应用（Tomcat 9 / JDK 8）
docker compose up -d --build

# 3) 查看状态：mysql 应为 healthy，app 为 running
docker compose ps

# 4) 跟随应用日志，确认无数据库初始化异常
docker compose logs -f app
```

说明：

- MySQL 容器首次启动会自动执行 `sql/` 下两个脚本（挂载为 `01-schema.sql`、`02-sample-books.sql`，**顺序由前缀保证**，不能直接挂载整个 `sql` 目录，否则 `add_sample_books.sql` 会按字母序排在前面从而跑在建库之前）。
- 应用连库参数通过环境变量注入（见第 5 节），无需改动 WAR。
- 数据库数据保存在命名卷 `mysql-data`，`docker compose down -v` 会清空数据，请谨慎使用。

访问：`http://localhost:8080/campus-book-trade/`

## 5. 方式 B：Linux 云服务器手工部署

```bash
# JDK 8
sudo apt update && sudo apt install -y openjdk-8-jdk

# Tomcat 9（不要装 Tomcat 10/11）
cd /opt
sudo wget https://archive.apache.org/dist/tomcat/tomcat-9/v9.0.85/bin/apache-tomcat-9.0.85.tar.gz
sudo tar -zxf apache-tomcat-9.0.85.tar.gz && sudo mv apache-tomcat-9.0.85 tomcat9
sudo chmod +x /opt/tomcat9/bin/*.sh

# MySQL 8
sudo apt install -y mysql-server
sudo systemctl enable --now mysql
mysql -uroot -p < sql/campus_book_trade.sql

# 部署
sudo cp target/campus-book-trade.war /opt/tomcat9/webapps/
sudo /opt/tomcat9/bin/startup.sh
tail -f /opt/tomcat9/logs/catalina.out
```

放行端口（两处都要做，缺一不可）：

```bash
# 1) 云控制台安全组：入方向 TCP 8080，源 0.0.0.0/0
# 2) 系统防火墙
sudo ufw allow 8080/tcp            # Ubuntu
sudo firewall-cmd --permanent --add-port=8080/tcp && sudo firewall-cmd --reload   # CentOS
```

### 数据库连接配置

`src/main/resources/db.properties` 为默认值，**启动时优先读取环境变量**，因此换环境不必重新打包：

| 环境变量 | 对应配置 | 示例 |
| --- | --- | --- |
| `DB_URL` | `url` | `jdbc:mysql://mysql:3306/campus_book_trade?...` |
| `DB_USERNAME` | `username` | `root` |
| `DB_PASSWORD` | `password` | `Cbt@123456` |

Tomcat 下设置方式：`bin/setenv.sh`（Windows 为 `setenv.bat`）

```bash
export DB_URL='jdbc:mysql://127.0.0.1:3306/campus_book_trade?useUnicode=true&characterEncoding=utf8&useSSL=false&serverTimezone=Asia/Shanghai&allowPublicKeyRetrieval=true'
export DB_USERNAME='cbt'
export DB_PASSWORD='Cbt@123456'
```

## 6. 可选：80 端口反向代理

`deploy/nginx.conf` 已提供配置，复制到 `/etc/nginx/conf.d/` 后：

```bash
sudo nginx -t && sudo systemctl reload nginx
```

此时访问 URL 变为 `http://<服务器IP>/`，上下文路径 `/campus-book-trade` 由后端保留（如需去掉需改写 `proxy_pass` 并同步调整 `cookie path`，不推荐）。

> 国内云服务器上用域名 + 80 端口需完成 ICP 备案；使用 IP + 8080 端口无需备案。

## 7. 部署后验证

```bash
# 1) 端口监听：应显示 *:8080 或 0.0.0.0:8080，若为 127.0.0.1:8080 说明被绑定到本地
ss -lntp | grep 8080

# 2) 健康检查（不依赖登录）
curl http://127.0.0.1:8080/campus-book-trade/health
# 期望：{"status":"UP","db":"UP","contextPath":"/campus-book-trade","serverTime":"..."}

# 3) 首页
curl -I http://127.0.0.1:8080/campus-book-trade/
# 期望：HTTP/1.1 200

# 4) 外部访问（在另一台机器/手机 4G 上）
curl -I http://<公网IP>:8080/campus-book-trade/
```

外部验证要求：

- 手机关闭 WiFi，使用 4G/5G，浏览器无痕模式访问完整 URL；
- 截图必须同时包含手机状态栏（显示 4G/5G、无 WiFi 图标）与浏览器地址栏完整公网 URL；
- 地址栏不得出现 `localhost`、`127.0.0.1`、`192.168.*`、`10.*`。

## 8. 故障排查

| 现象 | 可能原因 | 处理 |
| --- | --- | --- |
| 浏览器 404，Tomcat 首页正常 | 漏掉上下文路径 | 访问 `/campus-book-trade/` 而不是根路径 `/` |
| 404 且日志有 `NoSuchMethodError` / `ClassNotFoundException: javax.servlet.*` | 用了 Tomcat 10/11 | 换成 Tomcat 9.0.x |
| 500，日志 `数据库初始化失败：未找到 db.properties` | WAR 未正确构建或配置未打包 | 重新 `mvn clean package`，检查 `target/classes/db.properties` |
| 500，日志 `Access denied for user` | `db.properties` / 环境变量密码错误 | 核对 `DB_PASSWORD` 与 MySQL 实际密码 |
| 500，日志 `Public Key Retrieval is not allowed` | MySQL 8 认证 | URL 保留 `allowPublicKeyRetrieval=true` |
| 500，日志 `The server time zone value ... is unrecognized` | 时区参数缺失 | URL 保留 `serverTimezone=Asia/Shanghai` |
| 启动报 `Address already in use: bind` | 8080 被占用 | `netstat -ano \| findstr :8080`（Windows）或 `ss -lntp \| grep 8080`，改 `conf/server.xml` 端口后同步改访问 URL |
| 本机能访问，手机 4G 打不开 | 安全组未放行 / 系统防火墙未放行 | 两处都要放行 8080；`curl` 服务器自身公网 IP 验证 |
| 上传封面图 500 或重启后图片丢失 | `getRealPath` 指向解压目录，重部署被清空 | 演示期间勿重新部署；长期方案见 README「已知限制」 |
| 页面中文乱码 | 数据库/连接字符集非 utf8mb4 | 建库用脚本原样执行，URL 保留 `characterEncoding=utf8` |
| `docker compose up` 报 `no such file target/campus-book-trade.war` | 未先执行 Maven 打包 | 先 `mvn clean package -DskipTests` |

## 9. 部署验证记录

| 项目 | 结果 |
| --- | --- |
| 构建 | `mvn clean package -DskipTests` → BUILD SUCCESS，产物 `target/campus-book-trade.war` |
| 容器启动 | 【待填写：docker compose ps 输出】 |
| 健康检查 | 【待填写：/health 返回 JSON】 |
| 外部访问 | 【待填写：手机 4G 截图文件名】 |

> 说明：第 9 节需由部署者本人执行后填写真实输出，未执行前保持空白，不要预先勾选。
