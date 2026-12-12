# syntax=docker/dockerfile:1
#
# Content of the dev-setup workload kit (kit.yaml): Docker's general-purpose
# shell workload (Debian 13, the agent user with passwordless sudo, git, curl
# and a Docker engine inside the sandbox), pinned by digest. Nothing is added
# here: the install hook provisions the environment from the dev-setup
# repository, so the image is not a second source of tool versions.
FROM docker.io/sbx/shell:1.1.0@sha256:06f5bd2e29eae6e21babe5efb2c318fb23c8a83c9db828797d8039677c5c2908
