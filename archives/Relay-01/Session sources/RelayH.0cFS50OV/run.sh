python3 h.py && python3 check.py
ffmpeg -hide_banner -i Relay-01-H/Relay-H-Preview.wav -af ebur128=peak=true -f null - 2>&1 | tail -13
