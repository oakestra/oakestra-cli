package elevate

import (
	"fmt"
	"os"
	"os/exec"
	"strings"
	"syscall"

	"github.com/oakestra/oak-go-cli/internal/enact"
)

func HasRootPrivileges() bool {
	return os.Geteuid() == 0
}

// ReexecWithSudo confirms and then replaces oak with sudo running the given oak arguments.
func ReexecWithSudo(autoConfirm bool, args ...string) error {
	exe, err := os.Executable()
	if err != nil {
		return fmt.Errorf("resolve executable: %w", err)
	}
	sudoPath, err := exec.LookPath("sudo")
	if err != nil {
		return fmt.Errorf("sudo is unavailable (%w). Run oak as root", err)
	}

	sudoArgs := append([]string{"sudo", exe}, args...)
	plan := &enact.Plan{
		Info: "This command requires root privileges",
		Goal: "run it with sudo",
		Steps: []enact.Step{
			enact.FuncStep{
				Name: "Run: " + strings.Join(sudoArgs, " "),
				Fn: func() error {
					return syscall.Exec(sudoPath, sudoArgs, os.Environ())
				},
			},
		},
	}
	confirmed, err := plan.Execute(autoConfirm)
	if err != nil {
		return err
	}
	if !confirmed {
		return fmt.Errorf("root privileges required. Please run with sudo or as root")
	}
	return nil
}
