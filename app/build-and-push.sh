#!/bin/bash
set -e

DOCKER_USER="u745"
VERSION="${1:-latest}"

echo "🔨 Building and pushing images to Docker Hub ($DOCKER_USER)"
echo "Version: $VERSION"
echo ""

# Login to Docker Hub
echo "🔑 Logging in to Docker Hub..."
docker login

echo ""
echo "📦 Building Vote image..."
docker build -t $DOCKER_USER/vote-image:$VERSION ./vote/
docker tag $DOCKER_USER/vote-image:$VERSION $DOCKER_USER/vote-image:latest

echo ""
echo "📦 Building Result image..."
docker build -t $DOCKER_USER/result-image:$VERSION ./result/
docker tag $DOCKER_USER/result-image:$VERSION $DOCKER_USER/result-image:latest

echo ""
echo "📦 Building Worker image..."
docker build -t $DOCKER_USER/worker-image:$VERSION ./worker/
docker tag $DOCKER_USER/worker-image:$VERSION $DOCKER_USER/worker-image:latest

echo ""
echo "🚀 Pushing Vote image..."
docker push $DOCKER_USER/vote-image:$VERSION
docker push $DOCKER_USER/vote-image:latest

echo ""
echo "🚀 Pushing Result image..."
docker push $DOCKER_USER/result-image:$VERSION
docker push $DOCKER_USER/result-image:latest

echo ""
echo "🚀 Pushing Worker image..."
docker push $DOCKER_USER/worker-image:$VERSION
docker push $DOCKER_USER/worker-image:latest

echo ""
echo "✅ All images built and pushed successfully!"
echo ""
echo "Images:"
echo "  - $DOCKER_USER/vote-image:$VERSION"
echo "  - $DOCKER_USER/result-image:$VERSION"
echo "  - $DOCKER_USER/worker-image:$VERSION"
