import os, sys, stat, pycdlib, itertools
src, out, vol = sys.argv[1], sys.argv[2], sys.argv[3]   # src: folder containing "La Cue.app"
iso = pycdlib.PyCdlib()
iso.new(interchange_level=3, rock_ridge='1.09', vol_ident=vol.upper().replace(' ', '_')[:32])
cnt = itertools.count(1)
def add_dir(local, iso_parent):
    for name in sorted(os.listdir(local)):
        p = os.path.join(local, name); n = next(cnt)
        st = os.lstat(p)
        if stat.S_ISDIR(st.st_mode):
            ip = f"{iso_parent}/D{n}".replace('//', '/')
            iso.add_directory(ip, rr_name=name, file_mode=0o40755)
            add_dir(p, ip)
        elif stat.S_ISLNK(st.st_mode):
            iso.add_symlink(f"{iso_parent}/L{n}.;1".replace('//', '/'), rr_symlink_name=name, rr_path=os.readlink(p))
        else:
            mode = 0o100755 if st.st_mode & 0o111 else 0o100644
            iso.add_file(p, f"{iso_parent}/F{n}.;1".replace('//', '/'), rr_name=name, file_mode=mode)
add_dir(src, '/')
iso.add_symlink('/APPS.;1', rr_symlink_name='Applications', rr_path='/Applications')
iso.write(out); iso.close()
