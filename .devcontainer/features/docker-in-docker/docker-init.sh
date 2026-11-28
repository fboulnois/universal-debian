#!/bin/bash
# runs as root; omits `set -e` so setup failures do not block container startup
set -u

# remove stale PID files that prevent dockerd from starting
remove_stale_pid_files() {
  find /run \( -name 'docker*.pid' -o -name 'containerd*.pid' \) -delete
}

# enable cgroup v2 nesting using the approach from moby's hack/dind
enable_cgroup_nesting() {
  [ -f /sys/fs/cgroup/cgroup.controllers ] || return 0
  mkdir -p /sys/fs/cgroup/init
  xargs -rn1 < /sys/fs/cgroup/cgroup.procs > /sys/fs/cgroup/init/cgroup.procs || :
  sed -e 's/ / +/g' -e 's/^/+/' < /sys/fs/cgroup/cgroup.controllers \
    > /sys/fs/cgroup/cgroup.subtree_control
}

start_dockerd() {
  dockerd > /tmp/dockerd.log 2>&1 &
}

remove_stale_pid_files
enable_cgroup_nesting
start_dockerd

exec "$@"
