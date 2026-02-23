# Unprivileged containers do not bring up their network. This script brings it up with the configured network settings
set -euo pipefail

echo -e "------------------------------------------------------------------------\n"
echo -e "\033[1mEnsure you set the following in the container's /etc/pve/lxc/config on the Proxmox host:\033[0m\n\nlxc.apparmor.profile: unconfined\nlxc.cap.drop:\n"
echo -e "------------------------------------------------------------------------\n"

IP="192.168.7.104"
CIDR="24"
GW="192.168.7.1"
DNS1="192.168.7.69"
DNS2="1.1.1.1"
MASK="255.255.255.0"

# Bring interface up
ip link set eth0 up

# Assign IP address using variables
ip addr add "${IP}/${CIDR}" dev eth0

# Set default route
ip route replace default via "${GW}"

# Configure DNS
cat <<EOF >/etc/resolv.conf
nameserver ${DNS1}
nameserver ${DNS2}
EOF
