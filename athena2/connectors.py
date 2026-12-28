"""Opt-in remote mirrors via the user's existing rclone configuration.
Never sends local files or model prompts upstream. Team ACL exposure is disabled
for mirrors until source ACL synchronisation is implemented."""
class RemoteMirror:
    @staticmethod
    def validate(spec):
        if not isinstance(spec,str) or not re.fullmatch(r'[A-Za-z0-9][A-Za-z0-9_-]{0,62}:[^\x00\r\n]{1,2048}',spec):raise UserIssue('Use a configured rclone remote, for example company:Knowledge.')
        remote,folder=spec.split(':',1)
        if folder.startswith('/') or '..' in Path(folder).parts or '\\' in folder:raise UserIssue('Select a dedicated remote folder.')
        return remote,folder
    def sync(self,spec,dest):
        remote,_=self.validate(spec)
        binary=shutil.which('rclone')
        if not binary:raise UserIssue('Install rclone and configure an authorised remote first.')
        remotes=subprocess.run([binary,'listremotes'],capture_output=True,text=True,timeout=15,check=True)
        if remote+':' not in remotes.stdout.splitlines():raise UserIssue('Remote not configured in rclone.')
        dest=Path(dest)
        if dest.is_symlink() or not dest.is_dir() or dest.resolve()!=dest:raise UserIssue('Invalid private mirror destination.')
        # Only the destination is modified. This is a private, dedicated mirror.
        result=subprocess.run([binary,'sync',spec,str(dest),'--max-size',str(K_MAX_BYTES)+'B','--transfers','2','--checkers','4','--retries','1','--contimeout','15s','--timeout','45s','--exclude','**/.*','--exclude','.*'],capture_output=True,timeout=600)
        if result.returncode:raise UserIssue('Remote sync failed; the entire mirror is excluded until a successful refresh.')
