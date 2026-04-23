# GitHub 推送快速指南

## 🚀 最简单方案：使用 GitHub Actions CI/CD

当前 Docker 环境有网络限制，GitHub Actions 可以完美解决。

### 步骤 1：创建 GitHub 仓库（1 分钟）

1. 访问：https://github.com/new
2. 仓库名：`minimal-clickhouse-image`
3. 选择 Public
4. **不要** 勾选 "Initialize this repository"
5. 点击 "Create repository"

### 步骤 2：连接本地仓库到 GitHub（1 分钟）

```bash
# 替换 YOUR_USERNAME 为您的 GitHub 用户名
cd ~/ubuntu-data/clickhouse
git remote add origin https://github.com/YOUR_USERNAME/minimal-clickhouse-image.git

# 验证远程仓库
git remote -v
```

**示例**：
```bash
git remote add origin https://github.com/johndoe/minimal-clickhouse-image.git
```

### 步骤 3：推送代码到 GitHub（2 分钟）

```bash
# 推送当前分支
git push -u origin 001-minimal-clickhouse-image
```

**如果提示认证，使用个人访问令牌**：
1. GitHub → Settings → Developer settings → Personal access tokens
2. Generate new token → 选择 "repo" 权限
3. 复制令牌
4. 使用令牌推送：
```bash
git push https://YOUR_TOKEN@github.com/YOUR_USERNAME/minimal-clickhouse-image.git 001-minimal-clickhouse-image
```

### 步骤 4：查看 CI/CD 构建（自动执行）

推送后：
1. 访问 GitHub 仓库
2. 点击 "Actions" 标签
3. 查看 "Build and Test ClickHouse Minimal Image" 工作流
4. 等待构建完成（25-30 分钟）

**GitHub Actions 将自动执行**：
- ✅ 下载并构建 ClickHouse 25.8.18
- ✅ 创建最小镜像（≤250MB）
- ✅ 运行安全扫描
- ✅ 运行功能测试
- ✅ 验证镜像大小

### 步骤 5：获取构建的镜像

**选项 A：从 Docker Hub 下载**（需要配置 Secrets）

如果配置了 `DOCKER_USERNAME` 和 `DOCKER_PASSWORD`：
```bash
docker pull YOUR_USERNAME/clickhouse-minimal:25.8.18
```

**选项 B：下载构建产物**

从 GitHub Actions 下载构建的镜像层：
1. 进入成功的 Action run
2. 滚动到 "Upload Docker image" 步骤
3. 下载镜像文件

## 🔧 备选方案：修改 Dockerfile 完全禁用网络

如果必须在本地构建，修改 Dockerfile 移除所有网络依赖：

### 方案 1：预下载源码

```bash
# 1. 预下载 ClickHouse 源码到本地
git clone --branch v25.8.18 --depth 1 https://github.com/ClickHouse/ClickHouse.git /tmp/clickhouse-source

# 2. 修改 Dockerfile，移除 git clone，改为 COPY
# FROM git clone ... 改为 COPY ClickHouse-source /build/
```

### 方案 2：使用本地软件包

```bash
# 预下载所有需要的包到本地
mkdir -p packages
cd packages
# 手动下载所有 apk 包...（复杂，不推荐）
```

## 📊 方案对比

| 方案 | 时间 | 可靠性 | 推荐度 |
|-------|------|---------|--------|
| GitHub Actions CI/CD | 30 分钟 | ⭐⭐⭐⭐⭐ | **强烈推荐** |
| 预下载源码 | 5 分钟准备 + 30 分钟构建 | ⭐⭐⭐ | 可行 |
| 完全禁用网络 | 非常复杂 | ⭐ | 不推荐 |

## 🎯 立即行动（推荐）

**最快路径（3 分钟 + 30 分钟等待）**：

```bash
# 1. 连接到 GitHub（替换 YOUR_USERNAME）
cd ~/ubuntu-data/clickhouse
git remote add origin https://github.com/YOUR_USERNAME/minimal-clickhouse-image.git

# 2. 推送
git push -u origin 001-minimal-clickhouse-image

# 3. 访问 GitHub Actions 页面查看构建进度
# URL: https://github.com/YOUR_USERNAME/minimal-clickhouse-image/actions
```

## 📝 推送后的步骤

1. **等待构建**：25-30 分钟
2. **查看日志**：GitHub Actions → 点击成功的 run
3. **下载镜像**：从 Docker Hub pull 或下载构建产物
4. **测试镜像**：
   ```bash
   docker run -d --name clickhouse-test \
     -p 9000:9000 -p 8123:8123 -p 8443:8443 \
     YOUR_USERNAME/clickhouse-minimal:25.8.18
   
   sleep 30
   curl http://localhost:8123/ping
   ```

## 🚫 避免的方案

❌ **不要尝试修复 Docker 网络**
- 当前环境网络限制严格
- host、none、bridge 都有各种问题
- 修复网络配置会花费大量时间

❌ **不要手动下载所有包**
- 需要解析依赖树
- 可能遗漏依赖
- 维护成本高

## ✅ 总结

**推荐方案**：使用 GitHub Actions CI/CD

**理由**：
- ✅ 自动化，无需手动配置
- ✅ 网络环境稳定可靠
- ✅ 自动运行所有测试
- ✅ 构建历史记录完整
- ✅ 只需推送代码即可

**时间成本**：
- 推送准备：3 分钟
- 等待构建：30 分钟
- **总计**：33 分钟

相比手动修复网络问题可能需要的数小时，这是最明智的选择。

---

**状态**: 代码已准备推送 ✅ | 推荐 GitHub Actions CI/CD 🚀
