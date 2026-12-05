# Stand-ins for the commands the Huginn plugin's functions run, for its tests: ddev and the core's helpers, each
# call written to $LOG. Nothing here reaches a container or the network (the tests stand in for huginn_request).
#   FAIL   start: the server does not start again after a restore

trim_project_name() { :; }
drop_database() { echo "drop_database" >> "${LOG}" ; }
ddev_up() { ddev "$@" ; }
export_project_db() { echo "export_project_db $*" >> "${LOG}" ; }

ddev() {
  echo "ddev $*" >> "${LOG}" ;
  [ "$1" = start ] && [ "${FAIL:-}" = start ] && return 1 ;
  return 0 ;
}
rt_memory() { echo "rt_memory $*" >> "${LOG}" ; }
# The one-off container: its command line written to $LOG, its input to $LOG.input, and the answer of the plugin's
# script ("made <name>" or "removed <name>", from the input's NAME and ROLE).
oneoff_answer() { local in ; in="$(cat)" ; printf '%s' "${in}" > "${LOG}.input" ; local n r ; n="$(sed -n "s/^NAME = '\(.*\)'$/\1/p" <<< "${in}")" ; r="$(sed -n "s/^ROLE = '\(.*\)'$/\1/p" <<< "${in}")" ; [ "${FAIL:-}" = oneoff ] && { echo boom ; return 1 ; } ; if [ "$r" = remove ] ; then echo "removed $n" ; else echo "made $n" ; fi ; }
docker() { echo "docker $*" >> "${LOG}" ; case "$1" in network) echo "${NET_NAME:-ddev-hg1_default}" ;; run) oneoff_answer ;; esac ; }
podman() { echo "podman $*" >> "${LOG}" ; case "$1" in network) echo "${NET_NAME:-hg1_default}" ;; run) oneoff_answer ;; esac ; }
rt_kubectl() { echo "kubectl $*" >> "${LOG}" ; case "$*" in *" run "*) oneoff_answer ;; *"create secret"*) echo 'kind: Secret' ;; *) cat > /dev/null ;; esac ; }
