package main

import (
	"context"
	"flag"
	"fmt"
	"os"
	"time"

	// Import all Kubernetes client auth plugins (e.g. Azure, GCP, OIDC, etc.)
	// to ensure that exec-entrypoint and run can make use of them.
	_ "k8s.io/client-go/plugin/pkg/client/auth"

	"k8s.io/apimachinery/pkg/runtime"
	utilruntime "k8s.io/apimachinery/pkg/util/runtime"
	clientgoscheme "k8s.io/client-go/kubernetes/scheme"
	ctrl "sigs.k8s.io/controller-runtime"
	"sigs.k8s.io/controller-runtime/pkg/healthz"
	"sigs.k8s.io/controller-runtime/pkg/log/zap"
	metricsserver "sigs.k8s.io/controller-runtime/pkg/metrics/server"

	nixv1alpha1 "github.com/blind3dd/flightop/api/v1alpha1"
	"github.com/blind3dd/flightop/internal/controller"
	"github.com/blind3dd/flightop/internal/rollback"
	"github.com/blind3dd/flightop/internal/audit"
	"github.com/blind3dd/flightop/internal/updater"
	//+kubebuilder:scaffold:imports
)

var (
	scheme   = runtime.NewScheme()
	setupLog = ctrl.Log.WithName("setup")
)

func init() {
	utilruntime.Must(clientgoscheme.AddToScheme(scheme))

	utilruntime.Must(nixv1alpha1.AddToScheme(scheme))
	//+kubebuilder:scaffold:scheme
}

func main() {
	var metricsAddr string
	var enableLeaderElection bool
	var probeAddr string
	var enableRollback bool
	var enableAudit bool
	var auditInterval time.Duration
	var rollbackTimeout time.Duration
	var maxConcurrentUpdates int

	flag.StringVar(&metricsAddr, "metrics-bind-address", ":8080", "The address the metric endpoint binds to.")
	flag.StringVar(&probeAddr, "health-probe-bind-address", ":8081", "The address the probe endpoint binds to.")
	flag.BoolVar(&enableLeaderElection, "leader-elect", false,
		"Enable leader election for controller manager. "+
			"Enabling this will ensure there is only one active controller manager.")
	flag.BoolVar(&enableRollback, "enable-rollback", true, "Enable zero-downtime rollback capabilities.")
	flag.BoolVar(&enableAudit, "enable-audit", true, "Enable comprehensive auditing.")
	flag.DurationVar(&auditInterval, "audit-interval", 5*time.Minute, "Interval for running audits.")
	flag.DurationVar(&rollbackTimeout, "rollback-timeout", 10*time.Minute, "Timeout for rollback operations.")
	flag.IntVar(&maxConcurrentUpdates, "max-concurrent-updates", 3, "Maximum number of concurrent kube-system updates.")
	
	opts := zap.Options{
		Development: true,
	}
	opts.BindFlags(flag.CommandLine)
	flag.Parse()

	ctrl.SetLogger(zap.New(zap.UseFlagOptions(&opts)))

	mgr, err := ctrl.NewManager(ctrl.GetConfigOrDie(), ctrl.Options{
		Scheme: scheme,
		Metrics: metricsserver.Options{
			BindAddress: metricsAddr,
		},
		HealthProbeBindAddress: probeAddr,
		LeaderElection:         enableLeaderElection,
		LeaderElectionID:       "flightop.blind3dd.io",
		// LeaderElectionReleaseOnCancel defines if the leader should step down voluntarily
		// when the Manager ends. This requires the binary to immediately end when the
		// Manager is stopped, otherwise, this setting is unsafe. Setting this significantly
		// speeds up voluntary leader transitions as the new leader doesn't have to wait
		// LeaseDuration time first.
		//
		// In the default scaffold provided, the program ends immediately after
		// the manager stops, so would be fine to enable this option. However,
		// if you are doing or is intended to do any operation such as perform cleanups
		// after the manager stops then its usage might be unsafe.
		// LeaderElectionReleaseOnCancel: true,
	})
	if err != nil {
		setupLog.Error(err, "unable to start manager")
		os.Exit(1)
	}

	// Initialize rollback manager
	var rollbackManager *rollback.Manager
	if enableRollback {
		rollbackManager = rollback.NewManager(mgr.GetClient(), rollbackTimeout, maxConcurrentUpdates)
		setupLog.Info("Zero-downtime rollback manager initialized")
	}

	// Initialize audit manager
	var auditManager *audit.Manager
	if enableAudit {
		auditManager = audit.NewManager(mgr.GetClient(), auditInterval)
		setupLog.Info("Comprehensive audit manager initialized")
	}

	// Initialize kube-system updater
	updaterManager := updater.NewManager(mgr.GetClient(), rollbackManager, auditManager, maxConcurrentUpdates)

	if err = (&controller.NixPackageReconciler{
		Client:          mgr.GetClient(),
		Scheme:          mgr.GetScheme(),
		Updater:         updaterManager,
		RollbackManager: rollbackManager,
		AuditManager:    auditManager,
	}).SetupWithManager(mgr); err != nil {
		setupLog.Error(err, "unable to create controller", "controller", "NixPackage")
		os.Exit(1)
	}

	if err = (&controller.KubeSystemUpdateReconciler{
		Client:          mgr.GetClient(),
		Scheme:          mgr.GetScheme(),
		Updater:         updaterManager,
		RollbackManager: rollbackManager,
		AuditManager:    auditManager,
	}).SetupWithManager(mgr); err != nil {
		setupLog.Error(err, "unable to create controller", "controller", "KubeSystemUpdate")
		os.Exit(1)
	}

	if err = (&controller.ClusterUpdateReconciler{
		Client:          mgr.GetClient(),
		Scheme:          mgr.GetScheme(),
		Updater:         updaterManager,
		RollbackManager: rollbackManager,
		AuditManager:    auditManager,
	}).SetupWithManager(mgr); err != nil {
		setupLog.Error(err, "unable to create controller", "controller", "ClusterUpdate")
		os.Exit(1)
	}

	//+kubebuilder:scaffold:builder

	if err := mgr.AddHealthzCheck("healthz", healthz.Ping); err != nil {
		setupLog.Error(err, "unable to set up health check")
		os.Exit(1)
	}
	if err := mgr.AddReadyzCheck("readyz", healthz.Ping); err != nil {
		setupLog.Error(err, "unable to set up ready check")
		os.Exit(1)
	}

	// Start audit manager if enabled
	if auditManager != nil {
		go func() {
			if err := auditManager.Start(context.Background()); err != nil {
				setupLog.Error(err, "audit manager failed to start")
			}
		}()
	}

	setupLog.Info("starting manager")
	if err := mgr.Start(ctrl.SetupSignalHandler()); err != nil {
		setupLog.Error(err, "problem running manager")
		os.Exit(1)
	}
}
