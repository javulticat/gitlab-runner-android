# syntax=docker/dockerfile:1
ARG JAVA_VERSION=25
ARG UBUNTU_RELEASE
ARG ANDROID_CLI_VERSION=latest

FROM scratch AS git-lfs
ARG TARGETARCH
ARG GIT_LFS_VERSION
ADD https://github.com/git-lfs/git-lfs/releases/download/v${GIT_LFS_VERSION}/git-lfs-linux-${TARGETARCH}-v${GIT_LFS_VERSION}.tar.gz /git-lfs.tar.gz

FROM scratch AS android-cli-amd64
ENV ANDROID_CLI_ARCH=x86_64

FROM scratch AS android-cli-arm64
ENV ANDROID_CLI_ARCH=arm64

FROM android-cli-${TARGETARCH} AS android-cli
ARG ANDROID_CLI_VERSION
ADD --chmod=755 https://dl.google.com/android/cli/${ANDROID_CLI_VERSION}/linux_${ANDROID_CLI_ARCH}/android-cli /android

FROM eclipse-temurin:${JAVA_VERSION}-jdk${UBUNTU_RELEASE:+-}${UBUNTU_RELEASE}

ARG TARGETARCH
ARG ANDROID_CLI_VERSION
ARG GITLAB_RUNNER_VERSION=latest
ARG GIT_LFS_VERSION

LABEL org.opencontainers.image.title="gitlab-runner-android" \
    org.opencontainers.image.description="GitLab Runner with a JDK and the Android CLI baked in" \
    org.opencontainers.image.source="https://github.com/javulticat/gitlab-runner-android" \
    org.opencontainers.image.licenses="MIT" \
    io.github.javulticat.gitlab-runner-android.java-version="${JAVA_VERSION}" \
    io.github.javulticat.gitlab-runner-android.android-cli-version="${ANDROID_CLI_VERSION}" \
    io.github.javulticat.gitlab-runner-android.gitlab-runner-version="${GITLAB_RUNNER_VERSION}"

ADD --chmod=755 \
    https://gitlab-runner-downloads.s3.amazonaws.com/${GITLAB_RUNNER_VERSION}/binaries/gitlab-runner-linux-${TARGETARCH} \
    /usr/local/bin/gitlab-runner
COPY --from=android-cli /android /usr/local/bin/android

ENV ANDROID_HOME=/opt/android-sdk \
    CI_SERVER_URL=https://gitlab.com \
    RUNNER_EXECUTOR=shell \
    LISTEN_ADDRESS=""

RUN --mount=type=bind,from=git-lfs,source=/git-lfs.tar.gz,target=/tmp/git-lfs.tar.gz \
    apt-get update \
    && apt-get install --yes --no-install-recommends ca-certificates git openssh-client \
    && tar -xzf /tmp/git-lfs.tar.gz -C /usr/local/bin --strip-components=1 "git-lfs-${GIT_LFS_VERSION}/git-lfs" \
    && git lfs install --system \
    && rm -rf /var/lib/apt/lists/* \
    && useradd --create-home --skel /dev/null --uid 10001 runner \
    && install --directory --owner runner --group runner "$ANDROID_HOME"

EXPOSE 9252/tcp

COPY --chmod=755 entrypoint.sh /usr/local/bin/entrypoint.sh
USER runner
WORKDIR /home/runner
ENTRYPOINT ["/usr/local/bin/entrypoint.sh"]
