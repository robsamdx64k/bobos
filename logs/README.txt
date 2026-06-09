BobFarms UserLAnd Miner v1

Copy this folder into Ubuntu UserLAnd, then run:

  chmod +x install.sh
  ./install.sh
  source ~/.bashrc
  bf

Main commands after install:

  bf
  bf-config
  bf-install-xmrig
  mine-xmrig
  bf-status

This version is UserLAnd-first. It uses no-root safe XMRig config:
- huge pages disabled
- MSR disabled
- pool/wallet/worker generated from ~/bobfarms/configs/bf.env

Later, the Termux version can reuse this same menu/config layout.
