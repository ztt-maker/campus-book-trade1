# 校园二手教材交易系统运行镜像
# 构建前提：宿主机先执行 mvn clean package -DskipTests，生成 target/campus-book-trade.war
# 基础镜像固定为 Tomcat 9 + JDK 8：项目使用 javax.servlet，不能用 Tomcat 10/11
FROM tomcat:9.0-jdk8-temurin

ENV TZ=Asia/Shanghai \
    LANG=C.UTF-8 \
    CATALINA_OPTS="-Xms256m -Xmx512m -Dfile.encoding=UTF-8"

# 清掉官方镜像自带的示例应用，根路径不再出现 Tomcat 首页，避免干扰访问验证
RUN rm -rf /usr/local/tomcat/webapps/*

# WAR 文件名决定上下文路径：/campus-book-trade
COPY target/campus-book-trade.war /usr/local/tomcat/webapps/campus-book-trade.war

EXPOSE 8080

CMD ["catalina.sh", "run"]
