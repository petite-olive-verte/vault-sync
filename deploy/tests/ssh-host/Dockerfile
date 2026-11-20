# Hôte de test pour deploy.sh : un serveur SSH qui pilote le Docker de la
# machine de test par son socket, comme le serveur BetClash pilote le sien.
FROM docker:29.2.1-cli
# apk upgrade d'abord : l'image épinglée a vieilli, ses paquets (le client
# SSH notamment) doivent suivre ceux que les dépôts servent aujourd'hui.
RUN apk upgrade --no-cache \
 && apk add --no-cache openssh-server bash coreutils \
 && ssh-keygen -A \
 && sed -i 's/^root:!/root:*/' /etc/shadow \
 && sed -i 's/^#\?PermitRootLogin.*/PermitRootLogin prohibit-password/' /etc/ssh/sshd_config \
 && install -d -m 700 /root/.ssh \
 && install -d /opt/obsidian-sync /opt/frankendeploy/caddy/apps
CMD ["/usr/sbin/sshd", "-D", "-e"]
