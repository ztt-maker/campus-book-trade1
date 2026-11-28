# 校园二手教材交易系统（campus-book-trade）

JavaEE 8 课程项目：面向校内学生的二手教材发布、浏览、下单与评价系统。

## 技术栈

| 层次 | 技术 | 说明 |
| --- | --- | --- |
| 运行环境 | JDK 8（Temurin 1.8.0_504） | 课程基线 JDK 8/11 |
| Web 容器 | **Tomcat 9.0.x** | 仅支持 `javax.servlet`，**不可使用 Tomcat 10/11** |
| 构建工具 | Maven 3.9.14 | 打包方式 `war`，`finalName=campus-book-trade` |
| Web 层 | Servlet 4.0（`javax.servlet.*`）+ JSP 2.3 + JSTL 1.2 | 注解式 `@WebServlet` / `@WebFilter` |
| 持久层 | 原生 JDBC + `PreparedStatement` | 无 ORM，`DBUtil` 统一取连接与关资源 |
| 数据库 | MySQL 8.0（脚本兼容 5.7/9.0） | 库名 `campus_book_trade`，utf8mb4 |
| 文件上传 | commons-fileupload 1.5 + commons-io 2.11.0 | 封面图存 `webapps/<应用>/images` |

本项目使用 **JavaEE 8（`javax.*`）**，未引入 `jakarta.*`，未使用 Jakarta EE 9+/Tomcat 10+。

## 核心功能

- 游客：教材列表、按书名搜索、教材详情、注册 / 登录
- 学生：发布教材（含封面上传）、编辑 / 下架 / 删除自己的教材、下单、我的订单（确认完成 / 取消并回滚库存）、评价（须存在已完成订单且每书仅一次）、我的评价
- 管理员：教材管理 `/admin/book`、订单管理 `/admin/order`、用户管理 `/admin/user`

### 业务规则（非纯 CRUD）

| 规则 | 实现位置 |
| --- | --- |
| 不能购买自己发布的教材 | `CreateOrderServlet` |
| 下架教材不可下单、库存不足不可下单 | `CreateOrderServlet` + `BookDao.reduceStock` 条件更新防超卖 |
| 下单失败/取消订单自动回滚库存 | `CreateOrderServlet`、`UpdateOrderStatusServlet` |
| 只有买家本人、且订单为「待确认」才能改状态 | `UpdateOrderStatusServlet` |
| 只有完成交易的教材才能评价，且每书仅能评价一次 | `AddCommentServlet` + `OrderDao.hasFinishedOrder` |
| 普通用户不能访问 `/admin/*` | `AdminFilter` |

## 目录结构

```
campus-book-trade
├── pom.xml                      Maven 配置（war 打包）
├── Dockerfile                   Tomcat 9 运行镜像
├── docker-compose.yml           MySQL 8 + 应用一键启动
├── DEPLOY.md                    从零复现部署手册
├── sql/
│   ├── campus_book_trade.sql    建库建表 + 三条测试账号
│   └── add_sample_books.sql     可选：样例教材数据
├── deploy/nginx.conf            可选：80 端口反向代理
└── src/main/
    ├── java/com/campus/
    │   ├── entity/              实体类
    │   ├── dao/                 JDBC 数据访问
    │   ├── servlet/             控制器
    │   ├── filter/              登录拦截、管理员鉴权
    │   └── util/                DBUtil、MD5Util、UploadUtil
    ├── resources/db.properties  数据库连接配置（支持环境变量覆盖）
    └── webapp/                  JSP 页面、CSS、封面图
```

## 本地开发启动

1. 建库（脚本内含 `CREATE DATABASE` 与测试账号）：

   ```bash
   mysql -uroot -p < sql/campus_book_trade.sql
   mysql -uroot -p < sql/add_sample_books.sql   # 可选，样例教材
   ```

2. 修改 `src/main/resources/db.properties` 中的 `username` / `password`。
3. 构建并部署到 **Tomcat 9**：

   ```bash
   mvn clean package -DskipTests
   # 将 target/campus-book-trade.war 复制到 Tomcat 9 的 webapps 目录，启动 Tomcat
   ```

4. 访问 `http://localhost:8080/campus-book-trade/`

测试账号（密码均为 `123456`）：管理员 `admin`，学生 `student1`、`student2`。

## 部署

完整步骤、环境变量说明、外部访问验证方法与故障排查见 **[DEPLOY.md](DEPLOY.md)**。

- 容器方式：`docker compose up -d --build` → `http://<服务器IP>:8080/campus-book-trade/`
- 云服务器方式：JDK 8 + Tomcat 9 + MySQL 8，安全组放行 8080
- 健康检查：`GET /campus-book-trade/health`，正常返回 `{"status":"UP","db":"UP",...}`

## 配对部署验证

> 本项目已由【搭档姓名】在【操作系统 / JDK / Tomcat / MySQL 版本】环境中，依据 `DEPLOY.md` 独立部署成功。
> 证据：【搭档仓库中的部署记录 / issue 链接 / 截图文件名】。

（提交前请替换方括号内信息，并附真实证据。）

## 已知限制

- 封面图保存在 `webapps/campus-book-trade/images`，重新部署 WAR 会丢失（
  `UploadUtil` 使用 `ServletContext.getRealPath`）。生产环境应改为外部上传目录 + Nginx 静态映射。
- 会话存储在单机 Tomcat 内存中，多实例部署需引入 session 共享。
- 数据库连接未使用连接池，演示规模下可接受。
新增：增加图书分类筛选功能
- 新增：优化图书列表分页组件
  新增用户个人中心页面
